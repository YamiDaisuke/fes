import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let kindGroup = document.getElementById("sound-kind")
nonisolated(unsafe) private let speedSlider = document.getElementById("sound-speed")
nonisolated(unsafe) private let speedNumber = document.getElementById("sound-speed-number")
nonisolated(unsafe) private let loopStartSlider = document.getElementById("sound-loop-start")
nonisolated(unsafe) private let loopStartNumber = document.getElementById("sound-loop-start-number")
nonisolated(unsafe) private let loopEndSlider = document.getElementById("sound-loop-end")
nonisolated(unsafe) private let loopEndText = document.getElementById("sound-loop-end-text")

nonisolated(unsafe) private let kindClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-kind]").object,
       let kind = string(from: button.dataset.kind).flatMap(ChannelKind.init(rawValue:)) {
        changeKind(to: kind)
    }
    return .undefined
}

nonisolated(unsafe) private let speedChanged = JSClosure { _ in
    if let stop = faderValue(of: speedSlider, in: speedStops.indices) {
        dropSoundStroke()
        cart.soundEffects[soundSelection.soundEffect].ticksPerStep = speedStops[stop]
        soundEffectEdited()
    }
    return .undefined
}

nonisolated(unsafe) private let loopStartChanged = JSClosure { _ in
    if let start = faderValue(of: loopStartSlider, in: 0..<SoundEffect.stepCount) {
        dropSoundStroke()
        cart.soundEffects[soundSelection.soundEffect].loopStart = UInt8(start)
        soundEffectEdited()
    }
    return .undefined
}

nonisolated(unsafe) private let loopEndChanged = JSClosure { _ in
    if let end = faderValue(of: loopEndSlider, in: 0..<(SoundEffect.stepCount + 1)) {
        dropSoundStroke()
        cart.soundEffects[soundSelection.soundEffect].loopEnd = UInt8(end)
        soundEffectEdited()
    }
    return .undefined
}

func startSettingsControls() {
    _ = kindGroup.addEventListener("click", kindClicked)
    _ = speedSlider.addEventListener("input", speedChanged)
    _ = loopStartSlider.addEventListener("input", loopStartChanged)
    _ = loopEndSlider.addEventListener("input", loopEndChanged)
}

private func changeKind(to kind: ChannelKind) {
    let number = soundSelection.soundEffect
    guard kind != cart.soundEffects[number].kind else { return }
    if let refusal = kindRefusal(for: number) {
        showStatus(refusal)
        return
    }
    showStatus("")
    dropSoundStroke()
    stopSoundEffect()
    cart.soundEffects[number].changeKind(to: kind)
    soundEffectEdited()
}

func kindRefusal(for number: Int) -> String? {
    cart.firstPattern(playing: number).map { "Stays \(cart.soundEffects[number].kind) for music pattern \($0)." }
}

func redrawSettingsControls(of soundEffect: SoundEffect) {
    let isInMusic = cart.firstPattern(playing: soundSelection.soundEffect) != nil
    for kind in ChannelKind.allCases {
        let key = kindGroup.querySelector("[data-kind='\(kind)']")
        setPressed(key, kind == soundEffect.kind)
        _ = key.setAttribute("aria-disabled", isInMusic && kind != soundEffect.kind ? "true" : "false")
    }

    let speed = String(soundEffect.ticksPerStep)
    speedSlider.value = .string(String(speedStop(nearest: soundEffect.ticksPerStep)))
    speedNumber.textContent = .string(speed)
    _ = speedSlider.setAttribute("aria-valuetext", speed)

    let start = String(soundEffect.loopStart)
    let lastStep = Int(soundEffect.loopEnd) - 1
    let loop = soundEffect.loops ? "repeats steps \(start) to \(lastStep)" : "loop is off"
    loopStartSlider.value = .string(start)
    loopStartNumber.textContent = .string(start)
    _ = loopStartSlider.setAttribute("aria-valuetext", "\(start), \(loop)")
    loopEndSlider.value = .string(String(soundEffect.loopEnd))
    loopEndText.textContent = .string(soundEffect.loops ? "to step \(lastStep)" : "Loop is off")
    _ = loopEndSlider.setAttribute("aria-valuetext", loop)
}
