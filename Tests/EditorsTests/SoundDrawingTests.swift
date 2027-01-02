import Console
@testable import Editors
import Testing

private let layout = SoundGraphLayout(fittingWidth: 705, height: 445)
private let shownNotes = 24..<60
private let brush = SoundEffect.Step(tone: 1, volume: 12, effect: .vibrato, parameter: 0x44)

private func soundEffect(_ steps: [Int: SoundEffect.Step]) -> SoundEffect {
    var soundEffect = SoundEffect()
    for (index, step) in steps {
        soundEffect.steps[index] = step
    }
    return soundEffect
}

@Test func aStrokeThatStartsLeftOfTheGraphDrawsOnlyTheStepsInsideIt() {
    let start = layout.point(atX: -4 * layout.columnWidth, y: 0, for: .drawNotes, showing: shownNotes)
    let end = layout.point(atX: 9 * layout.columnWidth, y: 0, for: .drawNotes, showing: shownNotes)
    var drawn = SoundEffect()
    drawn.draw(.drawNotes, with: brush, from: start, to: end)
    let expected = Dictionary(uniqueKeysWithValues: (0...9).map { ($0, SoundEffect.Step(note: 59, tone: 1, volume: 12, effect: .vibrato, parameter: 0x44)) })
    #expect(drawn == soundEffect(expected))
}

@Test func theLineRightAfterTheLastStepAndThePixelLeftOfTheFirstAreOutsideTheGraph() {
    let steps = [-1, 0, layout.width - 2, layout.width - 1].map {
        layout.point(atX: $0, y: 0, for: .erase, showing: shownNotes).x
    }
    #expect(steps == [-1, 0, 31, 32])
}

@Test func aStrokeThatLeavesTheGraphReportsTheLastStepItDrew() {
    var drawn = SoundEffect()
    let leaving = drawn.draw(.erase, with: brush, from: ArtPoint(x: 28, y: 0), to: ArtPoint(x: 40, y: 0))
    let outside = drawn.draw(.erase, with: brush, from: ArtPoint(x: 40, y: 0), to: ArtPoint(x: 45, y: 0))
    #expect(leaving == ArtPoint(x: 31, y: 0))
    #expect(outside == nil)
}

@Test func drawingANoteGivesTheStepTheBrushsToneAndEffectButAHeardStepKeepsItsVolume() {
    var drawn = soundEffect([
        3: SoundEffect.Step(note: 30, tone: 2, volume: 5, effect: .slide, parameter: 9),
        4: SoundEffect.Step(note: 30, tone: 2, volume: 0, effect: .slide, parameter: 9),
    ])
    drawn.draw(.drawNotes, with: brush, from: ArtPoint(x: 3, y: 50), to: ArtPoint(x: 4, y: 50))
    #expect(drawn == soundEffect([
        3: SoundEffect.Step(note: 50, tone: 1, volume: 5, effect: .vibrato, parameter: 0x44),
        4: SoundEffect.Step(note: 50, tone: 1, volume: 12, effect: .vibrato, parameter: 0x44),
    ]))
}

@Test func drawingTheVolumeOfAnErasedStepBringsItsSoundBack() {
    let before = soundEffect([7: SoundEffect.Step(note: 30, tone: 2, volume: 5, effect: .slide, parameter: 9)])
    var drawn = before
    drawn.draw(.erase, with: brush, from: ArtPoint(x: 7, y: 0), to: ArtPoint(x: 7, y: 0))
    #expect(drawn.steps[7].volume == 0)
    drawn.draw(.drawVolume, with: brush, from: ArtPoint(x: 7, y: 5), to: ArtPoint(x: 7, y: 5))
    #expect(drawn == before)
}

@Test func drawingTheVolumeOfAStepThatNeverHadANoteStartsItAtC4ButAtVolumeZeroLeavesItAlone() {
    var drawn = SoundEffect()
    drawn.draw(.drawVolume, with: brush, from: ArtPoint(x: 6, y: 0), to: ArtPoint(x: 6, y: 0))
    #expect(drawn == SoundEffect())
    drawn.draw(.drawVolume, with: brush, from: ArtPoint(x: 7, y: 5), to: ArtPoint(x: 7, y: 5))
    #expect(drawn == soundEffect([7: SoundEffect.Step(note: 36, volume: 5)]))
}

@Test func aDrawnBarReachesTheFingerAndStaysBetweenSilentAndLoudest() {
    let bottomLine = layout.height - 1
    let topOfLevelOne = bottomLine - layout.volumeLevelHeight
    let volumes = [bottomLine + 50, bottomLine, bottomLine - 1, topOfLevelOne, topOfLevelOne - 1, -50].map {
        layout.point(atX: 0, y: $0, for: .drawVolume, showing: shownNotes).y
    }
    #expect(volumes == [0, 0, 1, 1, 2, 15])
}

@Test func aDrawnNoteIsTheRowUnderTheFingerHeldToTheShownNotes() {
    let lastRow = layout.effectsTop - 1
    let notes = [-50, 0, layout.noteHeight - 1, layout.noteHeight, lastRow, lastRow + 100].map {
        layout.point(atX: 0, y: $0, for: .drawNotes, showing: shownNotes).y
    }
    #expect(notes == [59, 59, 59, 58, 24, 24])
}

@Test func aStrokeStartsOnlyInItsToolsPartOfTheGraph() {
    let partEdges = [layout.effectsTop - 1, layout.effectsTop, layout.volumesTop - 1, layout.volumesTop]
    #expect(partEdges.map { layout.canStart(.drawNotes, atY: $0) } == [true, false, false, false])
    #expect(partEdges.map { layout.canStart(.drawVolume, atY: $0) } == [false, false, false, true])
    #expect(partEdges.allSatisfy { layout.canStart(.erase, atY: $0) })
}
