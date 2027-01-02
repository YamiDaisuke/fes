import Console
import Editors
import Testing

private func soundEffect(_ kind: ChannelKind = .pulse, ticksPerStep: UInt8 = 8) -> SoundEffect {
    var soundEffect = SoundEffect()
    soundEffect.kind = kind
    soundEffect.ticksPerStep = ticksPerStep
    return soundEffect
}

@Test func aBrushWithToneSevenIsHeldToTheHighestToneOfEachKindAndStaysChosen() {
    var selection = SoundSelection()
    selection.brush.tone = 7
    let tones = [ChannelKind.pulse, .noise, .wave].map { selection.brush(for: soundEffect($0)).tone }
    #expect(tones == [3, 1, 7])
}

@Test func theLengthFadersRightEndIsTheWholeStepAndItsLeftEndTwoTicksUnlessTheStepIsShorter() {
    let ends = [8, 2, 1].map { (speed: UInt8) in
        let soundEffect = soundEffect(ticksPerStep: speed)
        let lengths = soundEffect.effectLengths
        return [lengths.lowerBound, lengths.upperBound].map { length in
            var brush = SoundEffect.Step()
            brush.setEffectLength(length, in: soundEffect)
            #expect(brush.effectLength(in: soundEffect) == length)
            return brush.parameter
        }
    }
    #expect(ends == [[2, 0], [0, 0], [0, 0]])
}

@Test func aLengthLongerThanTheStepBecomesTheWholeStepButOtherEffectsKeepTheirParameter() {
    var selection = SoundSelection()
    selection.selectEffect(.slide)
    selection.brush.setEffectLength(5, in: soundEffect(ticksPerStep: 8))
    #expect(selection.brush(for: soundEffect(ticksPerStep: 4)).parameter == 0)
    #expect(selection.brush(for: soundEffect(ticksPerStep: 8)).parameter == 5)

    selection.selectEffect(.arpeggio)
    #expect(selection.brush(for: soundEffect(ticksPerStep: 4)).parameter == 0x47)
}
