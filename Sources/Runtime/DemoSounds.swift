import Console

extension DemoCart {
    public static func apuWithSounds() -> APU {
        var apu = APU()
        let soundEffects = [jump, coin, drum]
        apu.soundEffects.replaceSubrange(0..<soundEffects.count, with: soundEffects)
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

    private static func soundEffect(
        _ kind: ChannelKind, ticksPerStep: UInt8, _ steps: [SoundEffect.Step]
    ) -> SoundEffect {
        var soundEffect = SoundEffect()
        soundEffect.kind = kind
        soundEffect.ticksPerStep = ticksPerStep
        soundEffect.steps.replaceSubrange(0..<steps.count, with: steps)
        return soundEffect
    }

    private static func steps(
        _ notes: String, tone: UInt8 = 0, volume: UInt8 = 10, effect: SoundEffect.Effect = .none
    ) -> [SoundEffect.Step] {
        notes.split(separator: " ").map {
            SoundEffect.Step(note: note(String($0)), tone: tone, volume: volume, effect: effect)
        }
    }

    private static func note(_ name: String) -> UInt8 {
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let octave = name.last!.wholeNumberValue!
        return UInt8(names.firstIndex(of: String(name.dropLast()))! + 12 * (octave - 1))
    }
}
