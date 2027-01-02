import Console
@testable import Editors
import GoldenImage
import Storage
import Testing

private let layout = SoundGraphLayout(fittingWidth: 705, height: 445)

private func point(atX x: Int, y: Int) -> ArtPoint {
    layout.point(atX: x, y: y, for: .drawWave, showing: 24..<60)
}

@Test func aStrokeFromLeftOfTheGraphSetsTheBarsUpToItsEndAndNoOtherShapeOrSoundEffect() {
    let before = Cart(name: "", mainLua: "").sounds
    var drawn = before
    let start = point(atX: -4 * layout.columnWidth, y: 0)
    let end = point(atX: 9 * layout.columnWidth, y: 0)
    let lastDrawn = drawn.draw(.drawWave, onSoundEffect: 5, with: SoundEffect.Step(tone: 3), from: start, to: end)

    var expected = before
    for bar in 0...9 {
        expected.waveShapes[3].heights[bar] = 15
    }
    #expect(drawn == expected)
    #expect(lastDrawn == ArtPoint(x: 9, y: 15))
}

@Test func aBarReachesTheLevelUnderTheFingerAndStaysBetween0And15() {
    let bottomLine = 16 * layout.waveLevelHeight
    let topOfLevel0 = bottomLine - layout.waveLevelHeight
    let heights = [-500, 0, topOfLevel0 - 1, topOfLevel0, bottomLine, bottomLine + 500].map { point(atX: 0, y: $0).y }
    #expect(heights == [15, 15, 1, 0, 0, 0])
}

@Test func aWaveCountsOnlyTheWaveSoundEffectsThatCanBeHeardWithIt() {
    var cart = Cart(name: "", mainLua: "")
    for (number, kind, volume) in [(0, .wave, 9), (1, .wave, 1), (2, .wave, 0), (3, .pulse, 9)] as [(Int, ChannelKind, UInt8)] {
        cart.soundEffects[number].kind = kind
        cart.soundEffects[number].steps[4] = SoundEffect.Step(note: 40, tone: 3, volume: volume)
        cart.soundEffects[number].steps[5] = SoundEffect.Step(note: 40, tone: 3, volume: volume)
    }
    #expect(cart.soundEffectCount(hearingWave: 3) == 2)
}

@Test func theWaveGraphDrawsEveryHeightWithLighterLinesAndARingAroundTheChosenBar() throws {
    let image = waveShapeGraphImage(of: WaveShape.defaults[3], wave: 3, ringedBar: 9, layout: layout)
    try expectImageMatchesGolden(rgba: image.rgba, width: image.width, height: image.height, named: "wave-sine")
}

@Test func aWaveKeyShowsTheWholeShapeWithOnePixelPerBarAndLevel() throws {
    let image = waveShapeKeyImage(of: WaveShape.defaults[3], wave: 3)
    try expectImageMatchesGolden(rgba: image.rgba, width: image.width, height: image.height, named: "wave-key-sine")
}

@Test func aRingedBarCanBeDrawnWhileTheGraphAreaIsHiddenAndHasNoSize() {
    let hidden = SoundGraphLayout(fittingWidth: 0, height: 0)
    let image = waveShapeGraphImage(of: WaveShape.defaults[3], wave: 3, ringedBar: 31, layout: hidden)
    #expect(image.width == 65)
}
