import Synth

private let vibratoCycle = 32
private let vibratoPeak = vibratoCycle / 4

struct Voice {
    let soundEffect: Int
    private(set) var stepIndex = 0
    private var tick = 0
    private var lastHeardNote: UInt8?
    private var vibratoPosition = 0

    init(soundEffect: Int) {
        self.soundEffect = soundEffect
    }

    func registers(playing sound: SoundEffect) -> ChannelRegisters {
        let step = sound.steps[stepIndex]
        let wholeStep = Int(sound.ticksPerStep)
        let effectTicks = step.parameter == 0 ? wholeStep : min(Int(step.parameter), wholeStep)
        return ChannelRegisters(
            frequencyIn65536thsOfHz: frequencyIn65536thsOfHz(pitch: pitch(of: step, effectTicks: effectTicks)),
            volume: volume(of: step, effectTicks: effectTicks),
            tone: step.tone
        )
    }

    func next(in soundEffects: [SoundEffect]) -> Voice? {
        let sound = soundEffects[soundEffect]
        var next = self
        next.advance(in: sound)
        return next.isFinished(in: sound) ? nil : next
    }

    private func isFinished(in sound: SoundEffect) -> Bool {
        let isPastLastStep = stepIndex == SoundEffect.stepCount
        let isSilentFromHere = sound.steps[stepIndex...].allSatisfy { $0.volume == 0 }
        return isPastLastStep || (isSilentFromHere && !sound.loops)
    }

    private mutating func advance(in sound: SoundEffect) {
        let step = sound.steps[stepIndex]
        vibratoPosition = step.effect == .vibrato
            ? (vibratoPosition + Int(step.parameter >> 4)) % vibratoCycle
            : 0
        tick += 1
        guard tick >= sound.ticksPerStep else { return }
        if step.volume > 0 { lastHeardNote = step.note }
        tick = 0
        stepIndex += 1
        if sound.loops && stepIndex >= sound.loopEnd { stepIndex = Int(sound.loopStart) }
    }

    private func pitch(of step: SoundEffect.Step, effectTicks: Int) -> Int {
        let pitch = Int(step.note) * pitchUnitsPerSemitone
        let firstDigit = Int(step.parameter >> 4)
        let secondDigit = Int(step.parameter & 15)
        switch step.effect {
        case .slide:
            let start = Int(lastHeardNote ?? step.note) * pitchUnitsPerSemitone
            return start + (pitch - start) * min(tick + 1, effectTicks) / effectTicks
        case .vibrato:
            return pitch + secondDigit * triangle(at: vibratoPosition) / vibratoPeak
        case .arpeggio:
            return pitch + [0, firstDigit, secondDigit][tick % 3] * pitchUnitsPerSemitone
        case .none, .fadeIn, .fadeOut:
            return pitch
        }
    }

    private func volume(of step: SoundEffect.Step, effectTicks: Int) -> UInt8 {
        let volume = Int(step.volume)
        switch step.effect {
        case .fadeIn:
            return UInt8(volume * min(tick, effectTicks) / effectTicks)
        case .fadeOut:
            return UInt8(volume * max(effectTicks - 1 - tick, 0) / max(effectTicks - 1, 1))
        case .none, .slide, .vibrato, .arpeggio:
            return step.volume
        }
    }

    private func triangle(at position: Int) -> Int {
        switch position {
        case ..<vibratoPeak: position
        case ..<(3 * vibratoPeak): 2 * vibratoPeak - position
        default: position - vibratoCycle
        }
    }
}
