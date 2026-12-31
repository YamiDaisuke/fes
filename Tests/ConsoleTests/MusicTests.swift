import Console
import Synth
import Testing

private func sound(volume: UInt8, onSteps steps: [Int] = Array(0..<32)) -> SoundEffect {
    var sound = SoundEffect()
    sound.ticksPerStep = 1
    for step in steps { sound.steps[step].volume = volume }
    return sound
}

private func pattern(
    _ soundEffectNumbers: [Int?], startsLoop: Bool = false, loopsBack: Bool = false, stops: Bool = false
) -> MusicPattern {
    var pattern = MusicPattern()
    pattern.soundEffectNumbers.replaceSubrange(0..<soundEffectNumbers.count, with: soundEffectNumbers)
    pattern.startsLoop = startsLoop
    pattern.loopsBack = loopsBack
    pattern.stops = stops
    return pattern
}

private func apuWhereVolumeIsTheSoundEffectNumber(_ patterns: [Int: MusicPattern] = [:]) -> APU {
    var apu = APU()
    for volume in 1...15 { apu.soundEffects[volume] = sound(volume: UInt8(volume)) }
    for (index, pattern) in patterns { apu.musicPatterns[index] = pattern }
    return apu
}

private func volumes(_ apu: inout APU, channel: Int = 0, ticks: Int) -> [UInt8] {
    (0..<ticks).map { _ in apu.tick().channels[channel].volume }
}

private func patternsHeard(_ apu: inout APU, count: Int) -> [UInt8] {
    (0..<count).map { _ in
        let bar = volumes(&apu, ticks: 32)
        #expect(Set(bar).count == 1)
        return bar[0]
    }
}

@Test func aPatternLastsAsLongAsItsSlowestSoundEffect() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1, 2]), 1: pattern([3])])
    apu.soundEffects[1].ticksPerStep = 4
    apu.soundEffects[2].ticksPerStep = 8
    apu.startMusic(at: 0)
    let heard = volumes(&apu, ticks: 32 * 8 + 1)
    #expect(heard[127] == 1)
    #expect(heard[128..<256].allSatisfy { $0 == 0 })
    #expect(heard[256] == 3)
}

@Test func aLoopingSoundEffectRepeatsUntilItsPatternEnds() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1]), 1: pattern([2])])
    apu.soundEffects[1].loopEnd = 4
    apu.startMusic(at: 0)
    #expect(patternsHeard(&apu, count: 2) == [1, 2])
}

@Test func loopBackReturnsToTheNearestLoopStart() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([
        0: pattern([1], startsLoop: true), 1: pattern([2], startsLoop: true), 2: pattern([3], loopsBack: true),
    ])
    apu.startMusic(at: 0)
    #expect(patternsHeard(&apu, count: 6) == [1, 2, 3, 2, 3, 2])
}

@Test func aPatternThatStartsAndEndsALoopRepeatsItself() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1]), 1: pattern([2], startsLoop: true, loopsBack: true)])
    apu.startMusic(at: 0)
    #expect(patternsHeard(&apu, count: 4) == [1, 2, 2, 2])
}

@Test(arguments: [pattern([4], loopsBack: true), pattern([4], stops: true), MusicPattern()])
func loopBackWithoutALoopStartReturnsToWhereTheSongBeganNotIntoTheSongBefore(endOfSongBefore: MusicPattern) {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([
        0: pattern([1], startsLoop: true), 1: endOfSongBefore, 2: pattern([2]), 3: pattern([3], loopsBack: true),
    ])
    apu.startMusic(at: 2)
    #expect(patternsHeard(&apu, count: 5) == [2, 3, 2, 3, 2])
}

@Test func aSongStartedInItsMiddleLoopsBackToItsEarlierLoopStart() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1], startsLoop: true), 1: pattern([2]), 2: pattern([3], loopsBack: true)])
    apu.startMusic(at: 2)
    #expect(patternsHeard(&apu, count: 4) == [3, 1, 2, 3])
}

@Test func loopBackFromPatternZeroWithoutALoopStartRepeatsIt() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1], loopsBack: true)])
    apu.startMusic(at: 0)
    #expect(patternsHeard(&apu, count: 3) == [1, 1, 1])
}

@Test func stopEndsTheSongAfterItsPatternEvenWithLoopBack() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1], loopsBack: true, stops: true), 1: pattern([2])])
    apu.startMusic(at: 0)
    #expect(patternsHeard(&apu, count: 3) == [1, 0, 0])
}

@Test func anEmptyPatternEndsTheSong() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1]), 2: pattern([2])])
    apu.startMusic(at: 0)
    #expect(patternsHeard(&apu, count: 4) == [1, 0, 0, 0])
    apu.startMusic(at: 1)
    #expect(patternsHeard(&apu, count: 2) == [0, 0])
}

@Test func theLastPatternEndsTheSong() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1]), 63: pattern([2])])
    apu.startMusic(at: 63)
    #expect(patternsHeard(&apu, count: 3) == [2, 0, 0])
}

@Test func musicCoveredByASoundEffectKeepsTimeAndIsHeardAgainWhereTheSongIs() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1, 2])])
    for step in 0..<32 { apu.soundEffects[1].steps[step].note = UInt8(step) }
    var uncovered = apu
    uncovered.startMusic(at: 0)
    let song = (0..<32).map { _ in uncovered.tick() }

    apu.soundEffects[9] = sound(volume: 9, onSteps: [0, 1, 2, 3, 4])
    apu.startMusic(at: 0)
    let before = (0..<3).map { _ in apu.tick() }
    apu.play(soundEffect: 9, on: 0)
    let covered = (0..<5).map { _ in apu.tick() }
    let after = (0..<24).map { _ in apu.tick() }

    #expect(before == Array(song[0..<3]))
    #expect(covered.map { $0.channels[0].volume } == [9, 9, 9, 9, 9])
    #expect(covered.map { $0.channels[1] } == song[3..<8].map { $0.channels[1] })
    #expect(after == Array(song[8...]))
}

@Test func aSoundEffectEndsAfterItsLastStepWithVolumeButNotInAPauseOrALoop() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1])])
    apu.soundEffects[9] = sound(volume: 9, onSteps: [0, 3])
    apu.startMusic(at: 0)
    apu.play(soundEffect: 9, on: 0)
    #expect(volumes(&apu, ticks: 6) == [9, 0, 0, 9, 1, 1])
    apu.soundEffects[9].loopEnd = 6
    apu.play(soundEffect: 9, on: 0)
    #expect(volumes(&apu, ticks: 8) == [9, 0, 0, 9, 0, 0, 9, 0])
}

@Test func stoppingMusicLeavesSoundEffectsPlaying() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1, 2, 3, 4])])
    apu.startMusic(at: 0)
    apu.play(soundEffect: 9, on: 1)
    #expect(apu.tick().channels.map(\.volume) == [1, 9, 3, 4])
    apu.stopMusic()
    #expect(apu.tick().channels.map(\.volume) == [0, 9, 0, 0])
}

@Test func aThirdPulseSoundEffectReplacesTheOneThatStartedFirst() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber()
    func heard() -> [UInt8] {
        var copy = apu
        return Array(copy.tick().channels.map(\.volume)[0...1])
    }
    apu.play(soundEffect: 1)
    #expect(heard() == [1, 0])
    apu.play(soundEffect: 2)
    #expect(heard() == [1, 2])
    apu.play(soundEffect: 3)
    #expect(heard() == [3, 2])
    apu.play(soundEffect: 4)
    #expect(heard() == [3, 4])
    apu.play(soundEffect: 5, on: 1)
    apu.play(soundEffect: 6)
    #expect(heard() == [6, 5])
}

@Test func aDrumDoesNotChangeWhichPulseSoundEffectIsReplacedNext() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber()
    apu.soundEffects[4].kind = .noise
    for soundEffect in [1, 2, 4, 3] { apu.play(soundEffect: soundEffect) }
    #expect(apu.tick().channels.map(\.volume) == [3, 2, 0, 4])
}

@Test func aPulseSoundEffectAvoidsTheChannelMusicIsUsingWhenItCan() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1])])
    apu.startMusic(at: 0)
    apu.play(soundEffect: 8)
    apu.play(soundEffect: 9)
    #expect(apu.tick().channels.map(\.volume) == [9, 8, 0, 0])
}

@Test func aPulseSoundEffectCoversMusicRatherThanCuttingOffAnOlderSoundEffect() {
    var apu = apuWhereVolumeIsTheSoundEffectNumber([0: pattern([1, 2])])
    apu.soundEffects[8] = sound(volume: 8, onSteps: [0])
    apu.startMusic(at: 0)
    apu.play(soundEffect: 7, on: 0)
    apu.play(soundEffect: 8, on: 1)
    #expect(apu.tick().channels.map(\.volume) == [7, 8, 0, 0])
    apu.play(soundEffect: 9)
    #expect(apu.tick().channels.map(\.volume) == [7, 9, 0, 0])
}

@Test(arguments: [(ChannelKind.wave, 2), (.noise, 3)])
func waveAndNoiseSoundEffectsTakeTheirOwnChannel(kind: ChannelKind, channel: Int) {
    var apu = apuWhereVolumeIsTheSoundEffectNumber()
    apu.soundEffects[9].kind = kind
    apu.play(soundEffect: 9)
    #expect(apu.tick().channels.map(\.volume).firstIndex(of: 9) == channel)
}
