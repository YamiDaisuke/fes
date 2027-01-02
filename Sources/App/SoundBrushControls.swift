import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let effectGroup = document.getElementById("sound-brush-effect")
nonisolated(unsafe) private let toneGroup = document.getElementById("sound-brush-tone")
nonisolated(unsafe) private let parameterGroup = document.getElementById("sound-brush-parameter")
nonisolated(unsafe) private let lengthSlider = document.getElementById("sound-brush-length")
nonisolated(unsafe) private let lengthText = document.getElementById("sound-brush-length-text")
nonisolated(unsafe) private let firstDigitSlider = document.getElementById("sound-brush-digit-1")
nonisolated(unsafe) private let secondDigitSlider = document.getElementById("sound-brush-digit-2")

nonisolated(unsafe) private let effectClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-effect]").object,
       let effect = string(from: button.dataset.effect).flatMap({ UInt8($0) }).flatMap(SoundEffect.Effect.init(rawValue:)) {
        soundSelection.selectEffect(effect)
        showStatus(hint(for: effect))
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let toneClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-tone]").object,
       let tone = string(from: button.dataset.tone).flatMap({ UInt8($0) }) {
        dropSoundStroke()
        soundSelection.brush.tone = tone
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let lengthChanged = JSClosure { _ in
    let soundEffect = cart.soundEffects[soundSelection.soundEffect]
    if let length = faderValue(of: lengthSlider, in: Range(soundEffect.effectLengths)) {
        soundSelection.brush.setEffectLength(length, in: soundEffect)
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let firstDigitChanged = JSClosure { _ in
    if let digit = faderValue(of: firstDigitSlider, in: 0..<16) {
        soundSelection.brush.firstDigit = UInt8(digit)
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let secondDigitChanged = JSClosure { _ in
    if let digit = faderValue(of: secondDigitSlider, in: 0..<16) {
        soundSelection.brush.secondDigit = UInt8(digit)
        redrawSoundView()
    }
    return .undefined
}

func startBrushControls() {
    _ = effectGroup.addEventListener("click", effectClicked)
    _ = toneGroup.addEventListener("click", toneClicked)
    _ = lengthSlider.addEventListener("input", lengthChanged)
    _ = firstDigitSlider.addEventListener("input", firstDigitChanged)
    _ = secondDigitSlider.addEventListener("input", secondDigitChanged)
}

func redrawBrushControls(for soundEffect: SoundEffect) {
    let brush = soundSelection.brush(for: soundEffect)
    for effect in SoundEffect.Effect.allCases {
        setPressed(effectKey(effect), effect == brush.effect)
    }

    let kind = soundEffect.kind
    toneGroup.dataset.kind = .string("\(kind)")
    for tone in 0...kind.highestTone {
        setPressed(toneKey(tone, kind: kind), tone == brush.tone)
    }
    redrawWaveKeys()

    switch brush.effect {
    case .none:
        parameterGroup.dataset.faders = "none"
    case .slide, .fadeIn, .fadeOut:
        parameterGroup.dataset.faders = "length"
        redrawLength(of: brush, in: soundEffect)
    case .vibrato:
        parameterGroup.dataset.faders = "digits"
        redrawDigit(firstDigitSlider, name: "Rate", digit: brush.firstDigit, text: "\(brush.firstDigit)")
        redrawDigit(secondDigitSlider, name: "Depth", digit: brush.secondDigit, text: "\(brush.secondDigit)")
    case .arpeggio:
        parameterGroup.dataset.faders = "digits"
        redrawDigit(firstDigitSlider, name: "2nd note", digit: brush.firstDigit, text: "+\(brush.firstDigit)")
        redrawDigit(secondDigitSlider, name: "3rd note", digit: brush.secondDigit, text: "+\(brush.secondDigit)")
    }
}

func toneAndEffectName(of step: SoundEffect.Step, kind: ChannelKind) -> String {
    let tone = string(from: toneKey(step.tone, kind: kind).getAttribute("aria-label"))!
    let effect = string(from: effectKey(step.effect).getAttribute("aria-label"))!
    return "\(tone), \(effect.lowercased())"
}

private func toneKey(_ tone: UInt8, kind: ChannelKind) -> JSValue {
    toneGroup.querySelector("[data-tones='\(kind)'] [data-tone='\(tone)']")
}

private func effectKey(_ effect: SoundEffect.Effect) -> JSValue {
    effectGroup.querySelector("[data-effect='\(effect.rawValue)']")
}

private func redrawLength(of brush: SoundEffect.Step, in soundEffect: SoundEffect) {
    let lengths = soundEffect.effectLengths
    let length = brush.effectLength(in: soundEffect)
    let isWholeStep = length == lengths.upperBound
    // The browser holds a new value to the old min and max, so the value comes last.
    lengthSlider.min = .string(String(lengths.lowerBound))
    lengthSlider.max = .string(String(lengths.upperBound))
    lengthSlider.value = .string(String(length))
    lengthText.textContent = .string(isWholeStep ? "all" : String(length))
    _ = lengthSlider.setAttribute("aria-valuetext", isWholeStep ? "whole step" : String(length))
}

private func redrawDigit(_ slider: JSValue, name: String, digit: UInt8, text: String) {
    let id = string(from: slider.id)!
    document.getElementById("\(id)-name").textContent = .string(name)
    document.getElementById("\(id)-text").textContent = .string(text)
    slider.value = .string(String(digit))
    _ = slider.setAttribute("aria-valuetext", text)
}

private func hint(for effect: SoundEffect.Effect) -> String {
    switch effect {
    case .none: "No effect: plain notes."
    case .slide: "Slide: glides to the note."
    case .vibrato: "Vibrato: the note wobbles."
    case .arpeggio: "Arpeggio: three notes in turn."
    case .fadeIn: "Fade in: the step starts silent."
    case .fadeOut: "Fade out: the step ends silent."
    }
}
