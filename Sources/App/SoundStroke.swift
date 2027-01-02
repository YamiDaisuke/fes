import Console
import Editors
import JavaScriptKit

private struct SoundStroke {
    let tool: SoundTool
    let number: Int
    let soundsBefore: CartSounds
    var lastPoint: ArtPoint
    var lastDrawnPoint: ArtPoint?
}

nonisolated(unsafe) private var stroke: SoundStroke?

nonisolated(unsafe) let soundStroked = JSClosure { arguments in
    switch string(from: arguments[0]) {
    case "start":
        if shownView == .sound, let layout = shownSoundLayout, let position = strokePositions(arguments[1])?.first {
            leaveStepControls()
            startStroke(at: position, in: layout)
        }
    case "move":
        if let positions = strokePositions(arguments[1]) {
            continueStroke(to: positions)
        }
    case "end":
        dropSoundStroke()
    case "cancel":
        cancelStroke()
    default:
        break
    }
    return .undefined
}

func dropSoundStroke() {
    guard let ended = stroke else { return }
    if let drawnPoint = ended.lastDrawnPoint {
        switch ended.tool {
        case .drawNotes:
            soundSelection.step = drawnPoint.x
            soundSelection.brush.note = UInt8(drawnPoint.y)
        case .drawVolume, .erase:
            soundSelection.step = drawnPoint.x
        case .drawWave:
            soundSelection.waveBar = drawnPoint.x
            soundSelection.waveBarHeight = drawnPoint.y
        }
    }
    stroke = nil
    releaseWave(of: ended.number)
    recordSoundEdit(editName(ended.tool, of: ended.number), before: ended.soundsBefore)
}

private func cancelStroke() {
    guard let canceled = stroke else { return }
    cart.sounds = canceled.soundsBefore
    stroke = nil
    releaseWave(of: canceled.number)
    soundsChanged()
}

private func startStroke(at position: (x: Int, y: Int), in layout: SoundGraphLayout) {
    let number = soundSelection.soundEffect
    let tool = soundSelection.tool(for: cart.soundEffects[number])
    guard layout.canStart(tool, atY: position.y) else {
        showStatus(hint(for: tool))
        return
    }
    stroke = SoundStroke(
        tool: tool, number: number, soundsBefore: cart.sounds,
        lastPoint: layout.point(atX: position.x, y: position.y, for: tool, showing: soundSelection.shownNotes))
    if tool == .drawWave {
        holdWave(shownWave, of: number)
    }
    continueStroke(to: [position])
}

private func continueStroke(to positions: [(x: Int, y: Int)]) {
    guard var current = stroke, let layout = shownSoundLayout else { return }
    let drawnPointBefore = current.lastDrawnPoint
    var sounds = cart.sounds
    let brush = soundSelection.brush(for: sounds.soundEffects[current.number])
    for position in positions {
        let point = layout.point(atX: position.x, y: position.y, for: current.tool, showing: soundSelection.shownNotes)
        if let drawnPoint = sounds.draw(current.tool, onSoundEffect: current.number, with: brush, from: current.lastPoint, to: point) {
            current.lastDrawnPoint = drawnPoint
        }
        current.lastPoint = point
    }
    stroke = current
    if sounds != cart.sounds {
        cart.sounds = sounds
        updatePlayingSoundEffect()
        scheduleEditorRedraw()
    }
    if current.tool == .drawNotes, let drawnPoint = current.lastDrawnPoint, drawnPoint != drawnPointBefore {
        previewStep(drawnPoint.x, of: current.number)
    }
}
