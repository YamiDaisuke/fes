import Console
import JavaScriptKit
import Storage
import Synth

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let soundToggle = document.getElementById("sound-toggle")
nonisolated(unsafe) private let cartStatus = document.getElementById("cart-status")
private let previewTicks: UInt8 = 8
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
    if string(from: cartStatus.textContent) == soundOffMessage {
        showStatus("")
    }
    return .undefined
}

func startSoundPlayback() {
    _ = document.getElementById("sound-play").addEventListener("click", playClicked)
    _ = document.getElementById("sound-stop").addEventListener("click", stopClicked)
    _ = soundToggle.addEventListener("click", soundToggleClicked)
}

func stopSoundEffect() {
    apu.stop(channel: playingChannel)
    ringedPlayingStep = nil
}

func updatePlayingSoundEffect() {
    if playingStep != nil {
        apu.soundEffects = cart.soundEffects
    }
}

func previewStep(_ step: Int, of number: Int) {
    guard playingStep == nil else { return }
    let soundEffect = cart.soundEffects[number]
    var preview = SoundEffect()
    preview.kind = soundEffect.kind
    preview.ticksPerStep = previewTicks
    preview.steps[0] = soundEffect.steps[step]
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
