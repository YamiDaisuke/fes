import Console
@testable import Editors
import GoldenImage
import Testing

private func sound(_ kind: ChannelKind, notes: [Int], toneCount: Int) -> SoundEffect {
    var sound = SoundEffect()
    sound.kind = kind
    let effects = SoundEffect.Effect.allCases
    for (index, note) in notes.enumerated() {
        sound.steps[index] = SoundEffect.Step(
            note: UInt8(note), tone: UInt8(index % toneCount), volume: UInt8(1 + index % 15), effect: effects[index % effects.count])
    }
    return sound
}

private func expectGraph(
    of sound: SoundEffect, showing notes: Range<Int>, ringedStep: Int? = nil, matchesGolden name: String
) throws {
    let layout = SoundGraphLayout(fittingWidth: 705, height: 445)
    let image = soundEffectGraphImage(of: sound, showing: notes, ringedStep: ringedStep, layout: layout)
    try expectImageMatchesGolden(rgba: image.rgba, width: image.width, height: image.height, named: name)
}

@Test func pulseGraphDrawsEveryToneAndEffectAndNothingForSilentSteps() throws {
    var pulse = sound(.pulse, notes: Array(24..<48), toneCount: 4)
    pulse.steps[31] = SoundEffect.Step(note: 40, tone: 2, volume: 0, effect: .vibrato)
    try expectGraph(of: pulse, showing: 24..<60, matchesGolden: "sound-pulse-tones-and-effects")
}

@Test func waveGraphDrawsEightTones() throws {
    try expectGraph(of: sound(.wave, notes: Array(24..<56), toneCount: 8), showing: 24..<60, matchesGolden: "sound-wave-eight-tones")
}

@Test(arguments: [(60..<96, "sound-noise-window-at-the-top"), (0..<36, "sound-noise-window-at-the-bottom")])
func notesOutsideTheWindowMarkItsNearestEdge(window: Range<Int>, golden: String) throws {
    let everyThirdNote = Array(stride(from: 0, to: 96, by: 3))
    try expectGraph(of: sound(.noise, notes: everyThirdNote, toneCount: 2), showing: window, matchesGolden: golden)
}

@Test func aRingedStepsColumnIsRingedOverTheFullHeight() throws {
    let pulse = sound(.pulse, notes: Array(24..<48), toneCount: 4)
    try expectGraph(of: pulse, showing: 24..<60, ringedStep: 5, matchesGolden: "sound-playing-step-5")
}

@Test func aLoopIsBracketedFromItsFirstStepToItsLast() throws {
    var pulse = sound(.pulse, notes: Array(24..<48), toneCount: 4)
    pulse.loopStart = 4
    pulse.loopEnd = 12
    try expectGraph(of: pulse, showing: 24..<60, matchesGolden: "sound-loop-steps-4-to-11")
}

@Test(arguments: [(705, 445), (705, 457), (736, 445), (798, 486), (860, 750), (826, 886)])
func theGraphFitsItsAreaAndLeavesNoRoomForWiderStepsOrTallerNotes(width: Int, height: Int) {
    let layout = SoundGraphLayout(fittingWidth: width, height: height)
    let growthOfWiderSteps = SoundEffect.stepCount
    let growthOfTallerNotesAndVolumes = shownNoteCount + loudestVolume
    #expect((0..<growthOfWiderSteps).contains(width - layout.width))
    #expect((0..<growthOfTallerNotesAndVolumes).contains(height - layout.height))
}

@Test(arguments: [
    (heard: [45, 55], silent: nil, lowestShown: 32),
    (heard: [45, 55], silent: 95, lowestShown: 32),
    (heard: [2], silent: nil, lowestShown: 0),
    (heard: [95], silent: nil, lowestShown: 60),
    (heard: [], silent: 95, lowestShown: 24),
] as [(heard: [UInt8], silent: UInt8?, lowestShown: Int)])
func selectingASoundEffectCentersItsHeardNotesWithinTheLowestAndHighestNote(heard: [UInt8], silent: UInt8?, lowestShown: Int) {
    var sound = SoundEffect()
    for (index, note) in heard.enumerated() {
        sound.steps[index] = SoundEffect.Step(note: note, volume: 8)
    }
    if let silent {
        sound.steps[31] = SoundEffect.Step(note: silent, volume: 0)
    }
    var selection = SoundSelection()
    selection.lowestShownNote = 7
    selection.select(0, in: [sound])
    #expect(selection.lowestShownNote == lowestShown)
}

@Test(arguments: [(note: 20, lowestShown: 20), (note: 24, lowestShown: 24), (note: 59, lowestShown: 24), (note: 63, lowestShown: 28)])
func showingTheBrushNoteMovesTheShownNotesNoFurtherThanNeeded(note: UInt8, lowestShown: Int) {
    var selection = SoundSelection()
    selection.brush.note = note
    selection.scrollToBrushNote()
    #expect(selection.lowestShownNote == lowestShown)
}
