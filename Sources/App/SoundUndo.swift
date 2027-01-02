import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let soundView = document.getElementById("sound-view")
nonisolated(unsafe) private let undoKey = document.getElementById("sound-undo")
nonisolated(unsafe) private let redoKey = document.getElementById("sound-redo")

nonisolated(unsafe) private var soundHistory = EditHistory<CartSounds>()

nonisolated(unsafe) private let pressStarted = JSClosure { arguments in
    let isHeldKeyRepeating = arguments[0].repeat.boolean == true
    if !isHeldKeyRepeating {
        soundHistory.stopMerging()
    }
    return .undefined
}

func recordSoundEdit(_ edit: String, before: CartSounds, merging: Bool = false) {
    soundHistory.record(edit, before: before, after: cart.sounds, merging: merging)
    soundsChanged()
}

func soundsChanged() {
    keepRecoveryCopy()
    updatePlayingSoundEffect()
    redrawSoundView()
}

func clearSoundHistory() {
    soundHistory = EditHistory<CartSounds>()
}

private func undoSoundEdit() {
    dropSoundStroke()
    guard let step = soundHistory.undo(current: cart.sounds) else {
        showStatus("Nothing to undo.")
        return
    }
    cart.sounds = step.snapshot
    showStatus("Undid \(step.edit).")
    soundsChanged()
}

private func redoSoundEdit() {
    dropSoundStroke()
    guard let step = soundHistory.redo(current: cart.sounds) else {
        showStatus("Nothing to redo.")
        return
    }
    cart.sounds = step.snapshot
    showStatus("Redid \(step.edit).")
    soundsChanged()
}

func redrawSoundUndoKeys() {
    redrawHistoryKeys(of: soundHistory, undoKey: undoKey, redoKey: redoKey)
}

func startSoundUndo() {
    startHistoryKeys(in: .sound, undoKey: undoKey, redoKey: redoKey, undo: undoSoundEdit, redo: redoSoundEdit)
    _ = soundView.addEventListener("pointerdown", pressStarted)
    _ = soundView.addEventListener("keydown", pressStarted)
}
