import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let undoButton = document.getElementById("art-undo")
nonisolated(unsafe) private let redoButton = document.getElementById("art-redo")

nonisolated(unsafe) private var artHistory = EditHistory<CartArt>()

func recordArtEdit(_ edit: String, before: CartArt, merging: Bool = false) {
    artHistory.record(edit, before: before, after: cart.art, merging: merging)
    keepRecoveryCopy()
    redrawArtUndoButtons()
}

func clearArtHistory() {
    artHistory = EditHistory<CartArt>()
}

func stopArtHistoryMerging() {
    artHistory.stopMerging()
}

private func undoArtEdit() {
    dropArtStroke()
    guard let step = artHistory.undo(current: cart.art) else {
        showStatus("Nothing to undo.")
        return
    }
    cart.art = step.snapshot
    showStatus("Undid \(step.edit).")
    keepRecoveryCopy()
    redrawArtView()
}

private func redoArtEdit() {
    dropArtStroke()
    guard let step = artHistory.redo(current: cart.art) else {
        showStatus("Nothing to redo.")
        return
    }
    cart.art = step.snapshot
    showStatus("Redid \(step.edit).")
    keepRecoveryCopy()
    redrawArtView()
}

func redrawArtUndoButtons() {
    redrawHistoryKeys(of: artHistory, undoKey: undoButton, redoKey: redoButton)
}

func startArtUndo() {
    startHistoryKeys(in: .art, undoKey: undoButton, redoKey: redoButton, undo: undoArtEdit, redo: redoArtEdit)
}
