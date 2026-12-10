import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let undoKey = document.getElementById("map-undo")
nonisolated(unsafe) private let redoKey = document.getElementById("map-redo")

nonisolated(unsafe) private var mapHistory = EditHistory<CartMaps>()

func recordMapEdit(_ edit: String, before: CartMaps) {
    mapHistory.record(edit, before: before, after: cart.maps)
    keepRecoveryCopy()
    redrawMapUndoButtons()
}

func clearMapHistory() {
    mapHistory = EditHistory<CartMaps>()
}

private func undoMapEdit() {
    dropMapStroke()
    guard let step = mapHistory.undo(current: cart.maps) else {
        showStatus("Nothing to undo.")
        return
    }
    cart.maps = step.snapshot
    showStatus("Undid \(step.edit).")
    keepRecoveryCopy()
    redrawMapView()
}

private func redoMapEdit() {
    dropMapStroke()
    guard let step = mapHistory.redo(current: cart.maps) else {
        showStatus("Nothing to redo.")
        return
    }
    cart.maps = step.snapshot
    showStatus("Redid \(step.edit).")
    keepRecoveryCopy()
    redrawMapView()
}

func redrawMapUndoButtons() {
    redrawHistoryKeys(of: mapHistory, undoKey: undoKey, redoKey: redoKey)
}

nonisolated(unsafe) private let undoClicked = JSClosure { _ in
    undoMapEdit()
    return .undefined
}

nonisolated(unsafe) private let redoClicked = JSClosure { _ in
    redoMapEdit()
    return .undefined
}

nonisolated(unsafe) private let keyPressed = JSClosure { arguments in
    let event = arguments[0]
    guard shownView == .map, event.metaKey.boolean == true, string(from: event.key)?.lowercased() == "z",
        document.querySelector("dialog:modal").isNull
    else {
        return .undefined
    }
    _ = event.preventDefault()
    if event.shiftKey.boolean == true {
        redoMapEdit()
    } else {
        undoMapEdit()
    }
    return .undefined
}

func startMapUndo() {
    _ = undoKey.addEventListener("click", undoClicked)
    _ = redoKey.addEventListener("click", redoClicked)
    _ = document.addEventListener("keydown", keyPressed)
}
