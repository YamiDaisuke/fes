import Console
import JavaScriptKit
import Storage
import Synth

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let soundToggle = document.getElementById("sound-toggle")
private let previewTicks: UInt8 = 8
private let heldWaveVolume: UInt8 = 12
private let soundOffMessage = "Sound is off: turn it on in Game."

nonisolated(unsafe) private var apu = APU()
nonisolated(unsafe) private var playingChannel = 0
nonisolated(unsafe) private(set) var ringedPlayingStep: Int?
nonisolated(unsafe) private var isPreviewing = false

private var playingStep: Int? {
    isPreviewing ? nil : apu.playingStep(on: playingChannel)
}

nonisolated(unsafe) private let playClicked = JSClosure { _ in
    isPreviewing = false
    start(soundSelection.soundEffect, on: cart.apu)
    if string(from: soundToggle.getAttribute("aria-pressed")) == "false" {
        showStatus(soundOffMessage)
    }
    return .undefined
}

nonisolated(unsafe) private let stopClicked = JSClosure { _ in
    stopSoundEffect()
    redrawSoundGraph()
    return .undefined
}

nonisolated(unsafe) private let soundToggleClicked = JSClosure { _ in
    clearStatus(soundOffMessage)
    return .undefined
}

// A finger that is down when the app goes to the background may never send its end.
nonisolated(unsafe) private let pageShownOrHidden = JSClosure { _ in
    releaseWave(of: soundSelection.soundEffect)
    return .undefined
}

func startSoundPlayback() {
    _ = document.getElementById("sound-play").addEventListener("click", playClicked)
    _ = document.getElementById("sound-stop").addEventListener("click", stopClicked)
    _ = soundToggle.addEventListener("click", soundToggleClicked)
    _ = document.addEventListener("visibilitychange", pageShownOrHidden)
}

func stopSoundEffect() {
    apu.stop(channel: playingChannel)
    ringedPlayingStep = nil
}

func updatePlayingSoundEffect() {
    if cart.soundEffects[soundSelection.soundEffect].kind != APU.channelKinds[playingChannel] {
        stopSoundEffect()
        return
    }
    apu.waveShapes = cart.waveShapes
    if playingStep != nil {
        apu.soundEffects = cart.soundEffects
    }
}

func previewStep(_ step: Int, of number: Int) {
    preview(cart.soundEffects[number].steps[step], of: number, isHeld: false)
}

func holdWave(_ wave: Int, of number: Int) {
    let step = SoundEffect.Step(note: soundSelection.brush.note, tone: UInt8(wave), volume: heldWaveVolume)
    preview(step, of: number, isHeld: true)
}

func releaseWave(of number: Int) {
    if isPreviewing {
        apu.soundEffects[number].loopEnd = 0
    }
}

private func preview(_ step: SoundEffect.Step, of number: Int, isHeld: Bool) {
    guard playingStep == nil else { return }
    var preview = SoundEffect()
    preview.kind = cart.soundEffects[number].kind
    preview.ticksPerStep = previewTicks
    preview.loopEnd = isHeld ? 1 : 0
    preview.steps[0] = step
    var previewAPU = cart.apu
    previewAPU.soundEffects[number] = preview
    isPreviewing = true
    start(number, on: previewAPU)
}

private func start(_ number: Int, on newAPU: APU) {
    apu = newAPU
    playingChannel = APU.channelKinds.firstIndex(of: apu.soundEffects[number].kind)!
    apu.play(soundEffect: number, on: playingChannel)
}

func tickSoundView() -> APURegisters {
    if ringedPlayingStep != playingStep {
        ringedPlayingStep = playingStep
        scheduleEditorRedraw()
    }
    return apu.tick()
}
