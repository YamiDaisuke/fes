public struct EditHistory<Snapshot: Equatable> {
    public static var stepLimit: Int { 100 }

    private struct Step {
        let edit: String
        let snapshot: Snapshot
    }

    private var undoSteps: [Step] = []
    private var redoSteps: [Step] = []
    private var isMerging = false

    public init() {}

    public var nextUndo: String? { undoSteps.last?.edit }
    public var nextRedo: String? { redoSteps.last?.edit }

    public mutating func record(_ edit: String, before: Snapshot, after: Snapshot, merging: Bool = false) {
        guard before != after else { return }
        if merging && isMerging && undoSteps.last?.edit == edit {
            if undoSteps.last?.snapshot == after {
                undoSteps.removeLast()
                isMerging = false
            }
            return
        }
        undoSteps.append(Step(edit: edit, snapshot: before))
        redoSteps = []
        if undoSteps.count > Self.stepLimit {
            undoSteps.removeFirst()
        }
        isMerging = merging
    }

    public mutating func stopMerging() {
        isMerging = false
    }

    public mutating func undo(current: Snapshot) -> (edit: String, snapshot: Snapshot)? {
        guard let step = undoSteps.popLast() else { return nil }
        redoSteps.append(Step(edit: step.edit, snapshot: current))
        isMerging = false
        return (step.edit, step.snapshot)
    }

    public mutating func redo(current: Snapshot) -> (edit: String, snapshot: Snapshot)? {
        guard let step = redoSteps.popLast() else { return nil }
        undoSteps.append(Step(edit: step.edit, snapshot: current))
        return (step.edit, step.snapshot)
    }
}
