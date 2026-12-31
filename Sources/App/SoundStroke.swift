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
            startStroke(at: position, in: layout)
        }
    case "move":
        if let positions = strokePositions(arguments[1]) {
            continueStroke(to: positions)
        }
    case "end":
        dropSoundStroke()
    case "cancel":
        if let stroke {
            cart.soundEffects[stroke.number] = stroke.soundEffectBefore
        }
        dropSoundStroke()
    default:
        break
    }
    return .undefined
}

func dropSoundStroke() {
    guard stroke != nil else { return }
    stroke = nil
    soundEffectEdited()
}

private func soundEffectEdited() {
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
    for position in positions {
        let point = layout.point(atX: position.x, y: position.y, for: current.tool, showing: soundSelection.shownNotes)
        if let drawnPoint = soundEffect.draw(current.tool, with: soundSelection.brush, from: current.lastPoint, to: point) {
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
    if let drawnPoint = current.lastDrawnPoint, drawnPoint != drawnPointBefore {
        soundSelection.step = drawnPoint.x
        if current.tool == .drawNotes {
            previewStep(drawnPoint.x, of: current.number)
        }
    }
}
