import Console
import Synth
import Testing

private let c4: UInt8 = 36
private let a4: UInt8 = 45

private func sound(_ steps: [SoundEffect.Step], ticksPerStep: UInt8) -> SoundEffect {
    var sound = SoundEffect()
    sound.ticksPerStep = ticksPerStep
    sound.steps.replaceSubrange(0..<steps.count, with: steps)
    return sound
}

private func play(_ sound: SoundEffect, on channel: Int = 0, ticks: Int) -> [ChannelRegisters] {
    var apu = APU()
    apu.soundEffects[5] = sound
    apu.play(soundEffect: 5, on: channel)
    return (0..<ticks).map { _ in apu.tick().channels[channel] }
}

private func frequency(ofNote note: UInt8) -> UInt32 {
    play(sound([SoundEffect.Step(note: note, volume: 15)], ticksPerStep: 1), ticks: 1)[0].frequencyIn65536thsOfHz
}

private let risingVolumes = (0..<32).map { SoundEffect.Step(note: c4, volume: UInt8($0 % 15 + 1)) }

@Test func notesAreEqualTemperedFromC1ToB8() {
    #expect(frequency(ofNote: a4) == 440 << 16)
    #expect(frequency(ofNote: 57) == 880 << 16)
    let lowest = Double(frequency(ofNote: 0)) / 65536
    let highest = Double(frequency(ofNote: 95)) / 65536
    #expect(abs(lowest - 32.7032) < 0.0001)
    #expect(abs(highest - 7902.1328) < 0.0001)
    for note in UInt8(1)...95 {
        let ratio = Double(frequency(ofNote: note)) / Double(frequency(ofNote: note - 1))
        #expect(abs(ratio - 1.0594631) < 0.000001, "note \(note)")
    }
}

@Test func aStepLastsItsSoundEffectsTicks() {
    let played = play(sound(risingVolumes, ticksPerStep: 3), ticks: 9)
    #expect(played.map(\.volume) == [1, 1, 1, 2, 2, 2, 3, 3, 3])
}

@Test func aSoundEffectWithoutALoopIsSilentAfterItsLastStep() {
    let played = play(sound(risingVolumes, ticksPerStep: 2), ticks: 70)
    #expect(played[63].volume == 2)
    #expect(played[64...].allSatisfy { $0 == ChannelRegisters() })
}

@Test func aLoopRepeatsFromItsStartUpToButNotIncludingItsEnd() {
    var looping = sound(risingVolumes, ticksPerStep: 1)
    looping.loopStart = 4
    looping.loopEnd = 8
    #expect(play(looping, ticks: 17).map(\.volume) == [1, 2, 3, 4, 5, 6, 7, 8, 5, 6, 7, 8, 5, 6, 7, 8, 5])
}

@Test func aLoopEndMovedBehindThePlayingStepStillLoops() {
    var apu = APU()
    apu.soundEffects[0] = sound(risingVolumes, ticksPerStep: 1)
    apu.play(soundEffect: 0, on: 0)
    for _ in 0..<10 { _ = apu.tick() }
    apu.soundEffects[0].loopEnd = 4
    #expect((0..<5).map { _ in apu.tick().channels[0].volume } == [11, 1, 2, 3, 4])
}

@Test func aNoiseStepClocksEightTimesPerCycleAndToneOneIsShort() {
    let registers = play(sound([SoundEffect.Step(note: a4, tone: 1, volume: 9)], ticksPerStep: 1), on: 3, ticks: 1)[0]
    #expect(registers == ChannelRegisters(frequencyIn65536thsOfHz: 3520 << 16, volume: 9, tone: 1))
}

@Test func aWaveStepWritesItsShapeIntoTheWaveTable() {
    var apu = APU()
    apu.waveShapes[6].heights[3] = 2
    apu.soundEffects[0] = sound([
        SoundEffect.Step(note: c4, tone: 1, volume: 15),
        SoundEffect.Step(note: c4, tone: 6, volume: 15),
    ], ticksPerStep: 1)
    apu.play(soundEffect: 0, on: 2)
    #expect(apu.tick().waveTable == WaveShape.defaults[1].heights)
    #expect(apu.tick().waveTable == apu.waveShapes[6].heights)
}

@Test func aNoteAndToneOutOfRangePlayTheHighestNoteAndTheLastShape() {
    var apu = APU()
    apu.soundEffects[0] = sound([SoundEffect.Step(note: 255, tone: 255, volume: 15)], ticksPerStep: 1)
    apu.play(soundEffect: 0, on: 2)
    apu.play(soundEffect: 0, on: 3)
    let registers = apu.tick()
    let b8 = frequency(ofNote: 95)
    #expect(registers.channels[2].frequencyIn65536thsOfHz == b8)
    #expect(registers.channels[3].frequencyIn65536thsOfHz == b8 * 8)
    #expect(registers.waveTable == WaveShape.defaults[7].heights)
}

@Test func stoppingAChannelLeavesTheOthersPlaying() {
    var apu = APU()
    apu.soundEffects[0] = sound(risingVolumes, ticksPerStep: 1)
    for channel in 0..<4 { apu.play(soundEffect: 0, on: channel) }
    _ = apu.tick()
    apu.stop(channel: 1)
    #expect(apu.tick().channels.map(\.volume) == [2, 0, 2, 2])
}

@Test func playingOnABusyChannelStartsOverWithTheNewSoundEffect() {
    var apu = APU()
    apu.soundEffects[0] = sound(risingVolumes, ticksPerStep: 3)
    apu.soundEffects[1] = sound(risingVolumes.reversed(), ticksPerStep: 3)
    apu.play(soundEffect: 0, on: 0)
    for _ in 0..<4 { _ = apu.tick() }
    apu.play(soundEffect: 1, on: 0)
    #expect((0..<4).map { _ in apu.tick().channels[0].volume } == [2, 2, 2, 1])
}

@Test func defaultWaveShapesAreThirtyTwoHeightsCentredOnSilence() {
    #expect(WaveShape.defaults.count == 8)
    for shape in WaveShape.defaults {
        #expect(shape.heights.count == 32)
        #expect(shape.heights.reduce(0) { $0 + Int($1) } == 240)
    }
}
