import Console
import JavaScriptKit
import Storage
import Synth

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let soundToggle = document.getElementById("sound-toggle")

nonisolated(unsafe) private var apu = APU()
nonisolated(unsafe) private var playingChannel = 0
nonisolated(unsafe) private(set) var playingStep: Int?

nonisolated(unsafe) private let playClicked = JSClosure { _ in
    let number = soundSelection.soundEffect
    playingChannel = APU.channelKinds.firstIndex(of: cart.soundEffects[number].kind)!
    apu = cart.apu
    apu.play(soundEffect: number, on: playingChannel)
    if string(from: soundToggle.getAttribute("aria-pressed")) == "false" {
        showStatus("Sound is off. In Game, press Sound under the screen.")
    }
    return .undefined
}

nonisolated(unsafe) private let stopClicked = JSClosure { _ in
    stopSoundEffect()
    redrawSoundGraph()
    return .undefined
}

func startSoundPlayback() {
    _ = document.getElementById("sound-play").addEventListener("click", playClicked)
    _ = document.getElementById("sound-stop").addEventListener("click", stopClicked)
}

func stopSoundEffect() {
    apu.stop(channel: playingChannel)
    playingStep = nil
}

func tickSoundView() -> APURegisters {
    let step = apu.playingStep(on: playingChannel)
    if step != playingStep {
        playingStep = step
        scheduleEditorRedraw()
    }
    return apu.tick()
}
