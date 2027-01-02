import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let stepGroup = document.getElementById("sound-step-group")
nonisolated(unsafe) private let stepSlider = document.getElementById("sound-step")
nonisolated(unsafe) private let stepNumber = document.getElementById("sound-step-number")
nonisolated(unsafe) private let noteSlider = document.getElementById("sound-note")
nonisolated(unsafe) private let brushNoteName = document.getElementById("sound-note-name")
nonisolated(unsafe) private let volumeSlider = document.getElementById("sound-volume")
nonisolated(unsafe) private let volumeNumber = document.getElementById("sound-volume-number")
nonisolated(unsafe) private let setButton = document.getElementById("sound-step-set")

nonisolated(unsafe) private(set) var isStepCursorShown = false

nonisolated(unsafe) private let stepChanged = JSClosure { _ in
    if let step = faderValue(of: stepSlider, in: 0..<SoundEffect.stepCount) {
        soundSelection.step = step
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let noteChanged = JSClosure { _ in
    if let note = faderValue(of: noteSlider, in: 0..<(highestNote + 1)) {
        dropSoundStroke()
        soundSelection.brush.note = UInt8(note)
        soundSelection.scrollToBrushNote()
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let volumeChanged = JSClosure { _ in
    if let volume = faderValue(of: volumeSlider, in: 1..<(loudestVolume + 1)) {
        soundSelection.brush.volume = UInt8(volume)
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let setClicked = JSClosure { _ in
    dropSoundStroke()
    let number = soundSelection.soundEffect
    let tool = soundSelection.tool(for: cart.soundEffects[number])
    let brush = soundSelection.brush(for: cart.soundEffects[number])
    let height = tool == .drawVolume ? brush.volume : brush.note
    let point = ArtPoint(x: soundSelection.step, y: Int(height))
    let soundsBefore = cart.sounds
    cart.soundEffects[number].draw(tool, with: brush, from: point, to: point)
    if tool == .drawNotes {
        soundSelection.scrollToBrushNote()
        previewStep(point.x, of: number)
    }
    recordSoundEdit(editName(tool, of: number), before: soundsBefore)
    return .undefined
}

nonisolated(unsafe) private let stepFocusIn = JSClosure { _ in
    isStepCursorShown = true
    redrawSoundView()
    return .undefined
}

nonisolated(unsafe) private let stepFocusOut = JSClosure { arguments in
    if stepGroup.contains(arguments[0].relatedTarget).boolean != true {
        isStepCursorShown = false
        redrawSoundView()
    }
    return .undefined
}

func startStepControls() {
    _ = stepSlider.addEventListener("input", stepChanged)
    _ = noteSlider.addEventListener("input", noteChanged)
    _ = volumeSlider.addEventListener("input", volumeChanged)
    _ = setButton.addEventListener("click", setClicked)
    _ = stepGroup.addEventListener("focusin", stepFocusIn)
    _ = stepGroup.addEventListener("focusout", stepFocusOut)
}

func leaveStepControls() {
    if isStepCursorShown {
        _ = document.activeElement.blur()
    }
}

func redrawStepControls(of soundEffect: SoundEffect) {
    let stepIndex = String(soundSelection.step)
    let step = soundEffect.steps[soundSelection.step]
    let stepSound = step.volume == 0 ? "silent" : "\(noteName(Int(step.note))), volume \(step.volume)"
    stepSlider.value = .string(stepIndex)
    stepNumber.textContent = .string(stepIndex)
    _ = stepSlider.setAttribute("aria-valuetext", "\(stepIndex), \(stepSound)")

    let brush = soundSelection.brush
    let note = noteName(Int(brush.note))
    noteSlider.value = .string(String(brush.note))
    brushNoteName.textContent = .string(note)
    _ = noteSlider.setAttribute("aria-valuetext", note)
    volumeSlider.value = .string(String(brush.volume))
    volumeNumber.textContent = .string(String(brush.volume))

    let setLabel = switch soundSelection.tool(for: soundEffect) {
    case .drawNotes: "Set note"
    case .drawVolume: "Set volume"
    case .erase: "Erase step"
    case .drawWave: "Set bar"
    }
    setKeyText(setButton, setLabel)
}
