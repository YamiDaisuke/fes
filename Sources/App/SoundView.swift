import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let graphArea = document.getElementById("sound-graph-area")
nonisolated(unsafe) private let graphCanvas = document.getElementById("sound-graph")
nonisolated(unsafe) private let soundEffectSlider = document.getElementById("sound-effect")
nonisolated(unsafe) private let soundEffectNumber = document.getElementById("sound-effect-number")
nonisolated(unsafe) private let soundEffectSummary = document.getElementById("sound-effect-summary")
nonisolated(unsafe) private let shownNotesSlider = document.getElementById("sound-shown-notes")
nonisolated(unsafe) private let shownNotesRange = document.getElementById("sound-shown-notes-range")

nonisolated(unsafe) private var soundSelection = SoundSelection()

nonisolated(unsafe) private let soundClicked = JSClosure { _ in
    soundSelection.select(soundSelection.soundEffect, in: cart.soundEffects)
    show(.sound)
    redrawSoundView()
    _ = soundEffectSlider.focus()
    return .undefined
}

nonisolated(unsafe) private let soundEffectChanged = JSClosure { _ in
    if let number = string(from: soundEffectSlider.value).flatMap({ Int($0) }), cart.soundEffects.indices.contains(number) {
        soundSelection.select(number, in: cart.soundEffects)
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let shownNotesChanged = JSClosure { _ in
    if let note = string(from: shownNotesSlider.value).flatMap({ Int($0) }), SoundSelection.lowestShownNoteRange.contains(note) {
        soundSelection.lowestShownNote = note
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let soundResized = JSClosure { _ in
    redrawSoundView()
    return .undefined
}

func startSoundView() {
    _ = document.getElementById("show-sound").addEventListener("click", soundClicked)
    _ = soundEffectSlider.addEventListener("input", soundEffectChanged)
    _ = shownNotesSlider.addEventListener("input", shownNotesChanged)
    let resizeObserver = JSObject.global.ResizeObserver.function!.new(soundResized)
    _ = resizeObserver.observe!(graphArea)
}

private func redrawSoundView() {
    guard shownView == .sound else { return }
    let area = flooredSize(of: graphArea)
    let layout = SoundGraphLayout(fittingWidth: area.width, height: area.height)
    let soundEffect = cart.soundEffects[soundSelection.soundEffect]
    let notes = soundSelection.shownNotes
    blit(soundEffectGraphImage(of: soundEffect, showing: notes, layout: layout), into: graphCanvas)

    let number = String(soundSelection.soundEffect)
    let kindAndSpeed = "\(name(of: soundEffect.kind)), speed \(soundEffect.ticksPerStep)"
    let isSilent = soundEffect.steps.allSatisfy { $0.volume == 0 }
    soundEffectSlider.value = .string(number)
    _ = soundEffectSlider.setAttribute("aria-valuetext", "\(number), \(kindAndSpeed.lowercased())\(isSilent ? ", silent" : "")")
    soundEffectNumber.textContent = .string(number)
    soundEffectSummary.textContent = .string("\(kindAndSpeed)\n\(isSilent ? "Silent: it has no notes" : "Lower speed is faster")")

    let shownNotes = "\(noteName(notes.lowerBound)) to \(noteName(notes.upperBound - 1))"
    shownNotesSlider.value = .string(String(notes.lowerBound))
    _ = shownNotesSlider.setAttribute("aria-valuetext", shownNotes)
    shownNotesRange.textContent = .string(shownNotes)
}

private func name(of kind: ChannelKind) -> String {
    switch kind {
    case .pulse: "Pulse"
    case .wave: "Wave"
    case .noise: "Noise"
    }
}
