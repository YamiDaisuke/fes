import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document

func startHistoryKeys(
    in view: ShownView, undoKey: JSValue, redoKey: JSValue, undo: @escaping () -> Void, redo: @escaping () -> Void
) {
    _ = undoKey.addEventListener("click", JSClosure { _ in
        undo()
        return .undefined
    })
    _ = redoKey.addEventListener("click", JSClosure { _ in
        redo()
        return .undefined
    })
    _ = document.addEventListener("keydown", JSClosure { arguments in
        let event = arguments[0]
        guard shownView == view, event.metaKey.boolean == true, string(from: event.key)?.lowercased() == "z",
            document.querySelector("dialog:modal").isNull
        else {
            return .undefined
        }
        _ = event.preventDefault()
        if event.shiftKey.boolean == true {
            redo()
        } else {
            undo()
        }
        return .undefined
    })
}

func redrawHistoryKeys<Snapshot>(of history: EditHistory<Snapshot>, undoKey: JSValue, redoKey: JSValue) {
    _ = undoKey.setAttribute("aria-disabled", history.nextUndo == nil ? "true" : "false")
    _ = undoKey.setAttribute("aria-label", history.nextUndo.map { "Undo \($0)" } ?? "Undo")
    _ = redoKey.setAttribute("aria-disabled", history.nextRedo == nil ? "true" : "false")
    _ = redoKey.setAttribute("aria-label", history.nextRedo.map { "Redo \($0)" } ?? "Redo")
}
