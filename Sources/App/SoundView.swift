import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let soundView = document.getElementById("sound-view")
nonisolated(unsafe) private let editorGroup = document.getElementById("sound-editor")
nonisolated(unsafe) private let graphArea = document.getElementById("sound-graph-area")
nonisolated(unsafe) private let graphCanvas = document.getElementById("sound-graph")
nonisolated(unsafe) private let toolGroup = document.getElementById("sound-tool")
nonisolated(unsafe) private let soundEffectSlider = document.getElementById("sound-effect")
nonisolated(unsafe) private let soundEffectNumber = document.getElementById("sound-effect-number")
nonisolated(unsafe) private let soundEffectSummary = document.getElementById("sound-effect-summary")
nonisolated(unsafe) private let shownNotesSlider = document.getElementById("sound-shown-notes")
nonisolated(unsafe) private let shownNotesRange = document.getElementById("sound-shown-notes-range")

private let drawWaveRefusal = "Draw wave: only for wave sounds."

nonisolated(unsafe) var soundSelection = SoundSelection()
nonisolated(unsafe) private(set) var shownSoundLayout: SoundGraphLayout?

nonisolated(unsafe) private let soundClicked = JSClosure { _ in
    dropSoundStroke()
    soundSelection.select(soundSelection.soundEffect, in: cart.soundEffects)
    show(.sound)
    redrawSoundView()
    _ = soundEffectSlider.focus()
    return .undefined
}

nonisolated(unsafe) private let editorClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-editor]").object,
       let editor = string(from: button.dataset.editor).flatMap(SoundEditor.init(rawValue:)) {
        dropSoundStroke()
        stopSoundEffect()
        soundSelection.editor = editor
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let soundEffectChanged = JSClosure { _ in
    if let number = faderValue(of: soundEffectSlider, in: cart.soundEffects.indices) {
        dropSoundStroke()
        stopSoundEffect()
        if let refusal = kindRefusal(for: soundSelection.soundEffect) {
            clearStatus(refusal)
        }
        clearStatus(drawWaveRefusal)
        clearStatus(hint(for: .drawWave))
        soundSelection.select(number, in: cart.soundEffects)
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let shownNotesChanged = JSClosure { _ in
    if let note = faderValue(of: shownNotesSlider, in: Range(SoundSelection.lowestShownNoteRange)) {
        dropSoundStroke()
        soundSelection.lowestShownNote = note
        redrawSoundView()
    }
    return .undefined
}

nonisolated(unsafe) private let toolClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-tool]").object,
       let tool = string(from: button.dataset.tool).flatMap(SoundTool.init(rawValue:)) {
        if tool == .drawWave && cart.soundEffects[soundSelection.soundEffect].kind != .wave {
            showStatus(drawWaveRefusal)
            return .undefined
        }
        dropSoundStroke()
        soundSelection.tool = tool
        showStatus(hint(for: tool))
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
    _ = editorGroup.addEventListener("click", editorClicked)
    _ = toolGroup.addEventListener("click", toolClicked)
    _ = JSObject.global.fesArtView.onStroke(graphCanvas, soundStroked)
    startSoundPlayback()
    startStepControls()
    startBrushControls()
    startSettingsControls()
    startSoundUndo()
    _ = soundEffectSlider.addEventListener("input", soundEffectChanged)
    _ = shownNotesSlider.addEventListener("input", shownNotesChanged)
    let resizeObserver = JSObject.global.ResizeObserver.function!.new(soundResized)
    _ = resizeObserver.observe!(graphArea)
}

func redrawSoundView() {
    guard shownView == .sound else { return }
    soundView.dataset.editor = .string(soundSelection.editor.rawValue)
    for editor in SoundEditor.allCases {
        setPressed(editorGroup.querySelector("[data-editor='\(editor.rawValue)']"), editor == soundSelection.editor)
    }
    let soundEffect = cart.soundEffects[soundSelection.soundEffect]
    let chosenTool = soundSelection.tool(for: soundEffect)
    soundView.dataset.chosenTool = .string(chosenTool.rawValue)
    for tool in SoundTool.allCases {
        setPressed(toolGroup.querySelector("[data-tool='\(tool.rawValue)']"), tool == chosenTool)
    }
    let drawWaveKey = toolGroup.querySelector("[data-tool='\(SoundTool.drawWave.rawValue)']")
    _ = drawWaveKey.setAttribute("aria-disabled", soundEffect.kind == .wave ? "false" : "true")

    redrawSoundGraph()

    let number = String(soundSelection.soundEffect)
    let isSilent = soundEffect.steps.allSatisfy { $0.volume == 0 }
    let summary = if chosenTool == .drawWave {
        waveSummary(of: shownWave)
    } else {
        isSilent ? "Silent: it has no notes" : stepSummary(of: soundEffect)
    }
    soundEffectSlider.value = .string(number)
    _ = soundEffectSlider.setAttribute("aria-valuetext", "\(number), \(soundEffect.kind), speed \(soundEffect.ticksPerStep)\(isSilent ? ", silent" : "")")
    soundEffectNumber.textContent = .string(number)
    soundEffectSummary.textContent = .string(summary)

    let notes = soundSelection.shownNotes
    let shownNotes = "\(noteName(notes.lowerBound)) to \(noteName(notes.upperBound - 1))"
    shownNotesSlider.value = .string(String(notes.lowerBound))
    _ = shownNotesSlider.setAttribute("aria-valuetext", shownNotes)
    shownNotesRange.textContent = .string(shownNotes)

    redrawStepControls(of: soundEffect)
    redrawBrushControls(for: soundEffect)
    redrawSettingsControls(of: soundEffect)
    redrawSoundUndoKeys()
}

func redrawSoundGraph() {
    guard shownView == .sound else { return }
    let area = flooredSize(of: graphArea)
    let layout = SoundGraphLayout(fittingWidth: area.width, height: area.height)
    let soundEffect = cart.soundEffects[soundSelection.soundEffect]
    let image = if soundSelection.tool(for: soundEffect) == .drawWave {
        waveShapeGraphImage(
            of: cart.waveShapes[shownWave], wave: shownWave,
            ringedBar: isStepCursorShown ? soundSelection.waveBar : nil, layout: layout)
    } else {
        soundEffectGraphImage(
            of: soundEffect, showing: soundSelection.shownNotes,
            ringedStep: ringedPlayingStep ?? (isStepCursorShown ? soundSelection.step : nil), layout: layout)
    }
    blit(image, into: graphCanvas)
    shownSoundLayout = layout
}

func hint(for tool: SoundTool) -> String {
    switch tool {
    case .drawNotes: "Draw notes: drag over the notes."
    case .drawVolume: "Volume: drag the bars below."
    case .erase: "Erase: drag over steps."
    case .drawWave: "Draw wave: drag the bars."
    }
}

func editName(_ tool: SoundTool, of number: Int) -> String {
    switch tool {
    case .drawNotes: "sfx \(number) notes"
    case .drawVolume: "sfx \(number) volume"
    case .erase: "sfx \(number) erase"
    case .drawWave: "wave \(shownWave)"
    }
}

private func stepSummary(of soundEffect: SoundEffect) -> String {
    let step = soundEffect.steps[soundSelection.step]
    guard step.volume > 0 else { return "Step \(soundSelection.step): silent" }
    let isFade = step.effect == .fadeIn || step.effect == .fadeOut
    let sound = isFade && soundEffect.ticksPerStep == 1
        ? "Speed 1 mutes fades"
        : toneAndEffectName(of: step, kind: soundEffect.kind)
    return "Step \(soundSelection.step): \(noteName(Int(step.note))), vol. \(step.volume)\n\(sound)"
}
