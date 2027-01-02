import Console
import Editors
import JavaScriptKit

private struct SoundStroke {
    let tool: SoundTool
    let number: Int
    let soundEffectBefore: SoundEffect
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
        soundSelection.step = drawnPoint.x
        if ended.tool == .drawNotes {
            soundSelection.brush.note = UInt8(drawnPoint.y)
        }
    }
    stroke = nil
    soundEffectEdited()
}

private func cancelStroke() {
    guard let canceled = stroke else { return }
    cart.soundEffects[canceled.number] = canceled.soundEffectBefore
    stroke = nil
    soundEffectEdited()
}

func soundEffectEdited() {
    keepRecoveryCopy()
    updatePlayingSoundEffect()
    redrawSoundView()
}

private func startStroke(at position: (x: Int, y: Int), in layout: SoundGraphLayout) {
    let tool = soundSelection.tool
    guard layout.canStart(tool, atY: position.y) else {
        showStatus(hint(for: tool))
        return
    }
    let number = soundSelection.soundEffect
    stroke = SoundStroke(
        tool: tool, number: number, soundEffectBefore: cart.soundEffects[number],
        lastPoint: layout.point(atX: position.x, y: position.y, for: tool, showing: soundSelection.shownNotes))
    continueStroke(to: [position])
}

private func continueStroke(to positions: [(x: Int, y: Int)]) {
    guard var current = stroke, let layout = shownSoundLayout else { return }
    let drawnPointBefore = current.lastDrawnPoint
    var soundEffect = cart.soundEffects[current.number]
    let brush = soundSelection.brush(for: soundEffect)
    for position in positions {
        let point = layout.point(atX: position.x, y: position.y, for: current.tool, showing: soundSelection.shownNotes)
        if let drawnPoint = soundEffect.draw(current.tool, with: brush, from: current.lastPoint, to: point) {
            current.lastDrawnPoint = drawnPoint
        }
        current.lastPoint = point
    }
    stroke = current
    if soundEffect != cart.soundEffects[current.number] {
        cart.soundEffects[current.number] = soundEffect
        updatePlayingSoundEffect()
        scheduleEditorRedraw()
    }
    if current.tool == .drawNotes, let drawnPoint = current.lastDrawnPoint, drawnPoint != drawnPointBefore {
        previewStep(drawnPoint.x, of: current.number)
    }
}
