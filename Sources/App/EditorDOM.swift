import Editors
import JavaScriptKit

nonisolated(unsafe) private let artView = JSObject.global.fesArtView
nonisolated(unsafe) private var isEditorRedrawScheduled = false

nonisolated(unsafe) private let editorRedrawFrame = JSClosure { _ in
    isEditorRedrawScheduled = false
    redrawArtView()
    redrawMapView()
    redrawSoundGraph()
    return .undefined
}

func scheduleEditorRedraw() {
    guard !isEditorRedrawScheduled else { return }
    isEditorRedrawScheduled = true
    _ = JSObject.global.requestAnimationFrame!(editorRedrawFrame)
}

func flooredSize(of element: JSValue) -> (width: Int, height: Int) {
    let box = element.getBoundingClientRect()
    return (Int(box.width.number!.rounded(.down)), Int(box.height.number!.rounded(.down)))
}

func setPressed(_ button: JSValue, _ isPressed: Bool) {
    _ = button.setAttribute("aria-pressed", isPressed ? "true" : "false")
}

func redrawHistoryKeys<Snapshot>(of history: EditHistory<Snapshot>, undoKey: JSValue, redoKey: JSValue) {
    _ = undoKey.setAttribute("aria-disabled", history.nextUndo == nil ? "true" : "false")
    _ = undoKey.setAttribute("aria-label", history.nextUndo.map { "Undo \($0)" } ?? "Undo")
    _ = redoKey.setAttribute("aria-disabled", history.nextRedo == nil ? "true" : "false")
    _ = redoKey.setAttribute("aria-label", history.nextRedo.map { "Redo \($0)" } ?? "Redo")
}

func blit(_ image: RGBAImage, into canvas: JSValue) {
    canvas.width = .number(Double(image.width))
    canvas.height = .number(Double(image.height))
    // The address is valid only during this call, so fesArtView.blit copies the pixels before returning.
    image.rgba.withUnsafeBytes { bytes in
        _ = artView.blit(canvas, Double(UInt(bitPattern: bytes.baseAddress)))
    }
}
