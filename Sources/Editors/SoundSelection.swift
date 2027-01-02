import Console

let shownNoteCount = 36
let notesPerOctave = 12
private let c3 = 2 * notesPerOctave
let c4 = 3 * notesPerOctave
private let noteNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

public enum SoundEditor: String, CaseIterable {
    case soundEffects = "sound-effects"
    case music
}

public struct SoundSelection: Equatable {
    public static let lowestShownNoteRange = 0...(highestNote + 1 - shownNoteCount)

    public var editor = SoundEditor.soundEffects
    public private(set) var soundEffect = 0
    public var lowestShownNote = c3
    public var tool = SoundTool.drawNotes
    public var step = 0
    public var waveBar = 0
    public var waveBarHeight = 8
    public var brush = SoundEffect.Step(note: UInt8(c4), volume: 12)

    public init() {}

    public var shownNotes: Range<Int> { lowestShownNote..<(lowestShownNote + shownNoteCount) }

    public mutating func select(_ number: Int, in soundEffects: [SoundEffect]) {
        soundEffect = number
        let heardNotes = soundEffects[number].steps.filter { $0.volume > 0 }.map { Int($0.note) }
        guard let lowest = heardNotes.min(), let highest = heardNotes.max() else {
            lowestShownNote = c3
            return
        }
        let centered = (lowest + highest + 1 - shownNoteCount) / 2
        let range = Self.lowestShownNoteRange
        lowestShownNote = min(max(centered, range.lowerBound), range.upperBound)
    }

    public func tool(for soundEffect: SoundEffect) -> SoundTool {
        tool == .drawWave && soundEffect.kind != .wave ? .drawNotes : tool
    }

    public func brush(for soundEffect: SoundEffect) -> SoundEffect.Step {
        var brush = brush
        brush.tone = min(brush.tone, soundEffect.kind.highestTone)
        if brush.effect.hasLength, brush.parameter >= soundEffect.ticksPerStep {
            brush.parameter = 0
        }
        return brush
    }

    public mutating func selectEffect(_ effect: SoundEffect.Effect) {
        guard effect != brush.effect else { return }
        brush.effect = effect
        brush.parameter = effect.firstParameter
    }

    public mutating func scrollToBrushNote() {
        let note = Int(brush.note)
        lowestShownNote = min(max(lowestShownNote, note - shownNoteCount + 1), note)
    }
}

public func noteName(_ note: Int) -> String {
    "\(noteNames[note % notesPerOctave])\(note / notesPerOctave + 1)"
}
