import Synth

struct Voice {
    let soundEffect: Int
    private var stepIndex = 0
    private var tick = 0

    init(soundEffect: Int) {
        self.soundEffect = soundEffect
    }

    var isFinished: Bool { stepIndex == SoundEffect.stepCount }

    func registers(playing sound: SoundEffect) -> ChannelRegisters {
        let step = sound.steps[stepIndex]
        return ChannelRegisters(
            frequencyIn65536thsOfHz: frequencyIn65536thsOfHz(pitch: Int(step.note) * pitchUnitsPerSemitone),
            volume: step.volume,
            tone: step.tone
        )
    }

    mutating func advance(in sound: SoundEffect) {
        tick += 1
        guard tick >= sound.ticksPerStep else { return }
        tick = 0
        stepIndex += 1
        if sound.loops && stepIndex >= sound.loopEnd { stepIndex = Int(sound.loopStart) }
    }
}
