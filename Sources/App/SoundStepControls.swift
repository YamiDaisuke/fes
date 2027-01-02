import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let stepGroup = document.getElementById("sound-step-group")
nonisolated(unsafe) private let stepSlider = document.getElementById("sound-step")
nonisolated(unsafe) private let stepName = document.getElementById("sound-step-name")
nonisolated(unsafe) private let stepNumber = document.getElementById("sound-step-number")
nonisolated(unsafe) private let noteSlider = document.getElementById("sound-note")
nonisolated(unsafe) private let brushNoteName = document.getElementById("sound-note-name")
nonisolated(unsafe) private let volumeSlider = document.getElementById("sound-volume")
nonisolated(unsafe) private let volumeName = document.getElementById("sound-volume-name")
nonisolated(unsafe) private let volumeNumber = document.getElementById("sound-volume-number")
nonisolated(unsafe) private let setButton = document.getElementById("sound-step-set")

nonisolated(unsafe) private(set) var isStepCursorShown = false

private var isWaveToolChosen: Bool {
    soundSelection.tool(for: cart.soundEffects[soundSelection.soundEffect]) == .drawWave
}

nonisolated(unsafe) private let stepChanged = JSClosure { _ in
    if let column = faderValue(of: stepSlider, in: 0..<SoundEffect.stepCount) {
        if isWaveToolChosen {
            soundSelection.waveBar = column
        } else {
            soundSelection.step = column
        }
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
    if isWaveToolChosen {
        if let height = faderValue(of: volumeSlider, in: 0..<(highestWaveLevel + 1)) {
            soundSelection.waveBarHeight = height
        }
    } else if let volume = faderValue(of: volumeSlider, in: 1..<(loudestVolume + 1)) {
        soundSelection.brush.volume = UInt8(volume)
    }
    redrawSoundView()
    return .undefined
}

nonisolated(unsafe) private let setClicked = JSClosure { _ in
    dropSoundStroke()
    let number = soundSelection.soundEffect
    let tool = soundSelection.tool(for: cart.soundEffects[number])
    let brush = soundSelection.brush(for: cart.soundEffects[number])
    let point = switch tool {
    case .drawNotes, .erase: ArtPoint(x: soundSelection.step, y: Int(brush.note))
    case .drawVolume: ArtPoint(x: soundSelection.step, y: Int(brush.volume))
    case .drawWave: ArtPoint(x: soundSelection.waveBar, y: soundSelection.waveBarHeight)
    }
    let soundsBefore = cart.sounds
    cart.sounds.draw(tool, onSoundEffect: number, with: brush, from: point, to: point)
    if tool == .drawNotes {
        soundSelection.scrollToBrushNote()
        previewStep(point.x, of: number)
    }
    if tool == .drawWave {
        holdWave(shownWave, of: number)
        releaseWave(of: number)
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
    if isWaveToolChosen {
        let bar = soundSelection.waveBar
        redrawColumnFader(name: "Bar", column: bar, contents: "height \(cart.waveShapes[shownWave].heights[bar])")
        redrawHeightFader(name: "Height", lowest: 0, height: soundSelection.waveBarHeight)
    } else {
        let step = soundEffect.steps[soundSelection.step]
        let stepSound = step.volume == 0 ? "silent" : "\(noteName(Int(step.note))), volume \(step.volume)"
        redrawColumnFader(name: "Step", column: soundSelection.step, contents: stepSound)
        redrawHeightFader(name: "Volume", lowest: 1, height: Int(soundSelection.brush.volume))
    }

    let brush = soundSelection.brush
    let note = noteName(Int(brush.note))
    noteSlider.value = .string(String(brush.note))
    brushNoteName.textContent = .string(note)
    _ = noteSlider.setAttribute("aria-valuetext", note)

    let setLabel = switch soundSelection.tool(for: soundEffect) {
    case .drawNotes: "Set note"
    case .drawVolume: "Set volume"
    case .erase: "Erase step"
    case .drawWave: "Set bar"
    }
    setKeyText(setButton, setLabel)
}

private func redrawColumnFader(name: String, column: Int, contents: String) {
    _ = stepGroup.setAttribute("aria-label", name)
    stepName.textContent = .string(name)
    stepNumber.textContent = .string(String(column))
    stepSlider.value = .string(String(column))
    _ = stepSlider.setAttribute("aria-valuetext", "\(column), \(contents)")
}

private func redrawHeightFader(name: String, lowest: Int, height: Int) {
    volumeName.textContent = .string(name)
    volumeNumber.textContent = .string(String(height))
    // The browser holds a new value to the old min, so the value comes last.
    volumeSlider.min = .string(String(lowest))
    volumeSlider.value = .string(String(height))
}
