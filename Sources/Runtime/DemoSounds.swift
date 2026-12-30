import Console

extension DemoCart {
    public static func apuWithSounds() -> APU {
        var apu = APU()
        let soundEffects = [
            jump, coin, drum, pulseTones, waveShapes, noiseTones, stepEffects,
            firstMelody, secondMelody, chords, bass, beat,
        ]
        apu.soundEffects.replaceSubrange(0..<soundEffects.count, with: soundEffects)
        apu.musicPatterns[0].soundEffectNumbers = [nil, 7, 10, 11]
        apu.musicPatterns[0].startsLoop = true
        apu.musicPatterns[1].soundEffectNumbers = [9, 8, 10, 11]
        apu.musicPatterns[1].loopsBack = true
        return apu
    }

    private static let jump = soundEffect(
        .pulse, ticksPerStep: 4,
        steps("A3", tone: 2, volume: 12) + steps("A4 E5", tone: 2, volume: 10, effect: .slide)
    )

    private static let coin = soundEffect(
        .pulse, ticksPerStep: 5,
        steps("B5 E6", tone: 2) + steps("E6", tone: 2, volume: 7) + steps("E6", tone: 2, volume: 5, effect: .fadeOut)
    )

    private static let drum = soundEffect(
        .noise, ticksPerStep: 4,
        steps("C5", volume: 14) + steps("G4", volume: 10) + steps("C4", volume: 7, effect: .fadeOut)
    )

    private static let pulseTones = soundEffect(
        .pulse, ticksPerStep: 8,
        (0..<4).flatMap { steps("C4 E4 G4 C5 - - - .", tone: $0) }
    )

    private static let waveShapes = soundEffect(
        .wave, ticksPerStep: 12,
        (0..<8).flatMap { steps("C3 C4 - .", tone: $0, volume: 12) }
    )

    private static let noiseTones = soundEffect(
        .noise, ticksPerStep: 8,
        (0..<2).flatMap { steps("C3 - - . C4 - - . C5 - - . C6 - - .", tone: $0) }
    )

    private static let stepEffects = soundEffect(
        .pulse, ticksPerStep: 15,
        steps("C4 - .", tone: 2)
            + steps("C4", tone: 2) + steps("C5", tone: 2, effect: .slide) + steps("C5 .", tone: 2)
            + steps("A4 - - - .", tone: 2, effect: .vibrato, parameter: 0x48)
            + steps("C4 - - - .", tone: 2, effect: .arpeggio, parameter: majorChord)
            + steps("C5 . C5 .", tone: 2, effect: .fadeIn)
            + steps("C5 . C5 .", tone: 2, effect: .fadeOut)
    )

    private static let firstMelody = soundEffect(
        .pulse, ticksPerStep: 6,
        steps("E5 - G5 - C6 - G5 . A5 - E5 - C5 - E5 . F5 - A5 - C6 - A5 .", tone: 1, volume: 9)
            + steps("G5 - - - - - - .", tone: 1, volume: 9, effect: .vibrato, parameter: 0x44)
    )

    private static let secondMelody = soundEffect(
        .pulse, ticksPerStep: 6,
        steps("E5 - G5 - C6 - G5 . A5 - C6 - A5 - E5 . F5 - F5 . A5 - F5 . D5 - E5 - D5 - B4 .", tone: 1, volume: 9)
    )

    private static let majorChord: UInt8 = 0x47
    private static let minorChord: UInt8 = 0x37

    private static let chords = soundEffect(
        .pulse, ticksPerStep: 6,
        steps("C4 - - - - - - .", volume: 7, effect: .arpeggio, parameter: majorChord)
            + steps("A3 - - - - - - .", volume: 7, effect: .arpeggio, parameter: minorChord)
            + steps("F3 - - - - - - . G3 - - - - - - .", volume: 7, effect: .arpeggio, parameter: majorChord)
    )

    private static let bass = soundEffect(
        .wave, ticksPerStep: 6,
        ["C3", "A2", "F2", "G2"].flatMap {
            steps($0, tone: 4, volume: 12, effect: .slide) + steps("\($0) - . \($0) - - .", tone: 4, volume: 12)
        }
    )

    private static let beat: SoundEffect = {
        var beat = soundEffect(
            .noise, ticksPerStep: 6,
            steps("C4 . C7 . G5 . C7 .", volume: 8, effect: .fadeOut)
        )
        beat.loopEnd = 8
        return beat
    }()

    private static func soundEffect(
        _ kind: ChannelKind, ticksPerStep: UInt8, _ steps: [SoundEffect.Step]
    ) -> SoundEffect {
        var soundEffect = SoundEffect()
        soundEffect.kind = kind
        soundEffect.ticksPerStep = ticksPerStep
        soundEffect.steps.replaceSubrange(0..<steps.count, with: steps)
        return soundEffect
    }

    private static let hold = "-"
    private static let silence = "."

    private static func steps(
        _ notes: String, tone: UInt8 = 0, volume: UInt8 = 10,
        effect: SoundEffect.Effect = .none, parameter: UInt8 = 0
    ) -> [SoundEffect.Step] {
        var lastNote = SoundEffect.Step()
        return notes.split(separator: " ").map(String.init).map { text in
            if text == silence { return SoundEffect.Step() }
            if text != hold {
                lastNote = SoundEffect.Step(
                    note: note(text), tone: tone, volume: volume, effect: effect, parameter: parameter)
            }
            return lastNote
        }
    }

    private static func note(_ name: String) -> UInt8 {
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let octave = name.last!.wholeNumberValue!
        return UInt8(names.firstIndex(of: String(name.dropLast()))! + 12 * (octave - 1))
    }
}
