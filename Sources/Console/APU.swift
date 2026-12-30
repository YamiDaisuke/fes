import Synth

public struct APU {
    public static let channelKinds: [ChannelKind] = [.pulse, .pulse, .wave, .noise]
    // The largest power of two that keeps B8's clock inside the frequency register.
    private static let noiseClocksPerCycle: UInt32 = 8

    public var soundEffects = [SoundEffect](repeating: SoundEffect(), count: 64)
    public var waveShapes = WaveShape.defaults
    private var voices = [Voice?](repeating: nil, count: channelKinds.count)

    public init() {}

    public mutating func play(soundEffect: Int, on channel: Int) {
        voices[channel] = Voice(soundEffect: soundEffect)
    }

    public mutating func stop(channel: Int) {
        voices[channel] = nil
    }

    public mutating func tick() -> APURegisters {
        var registers = APURegisters()
        for channel in voices.indices {
            guard var voice = voices[channel] else { continue }
            let sound = soundEffects[voice.soundEffect]
            var channelRegisters = voice.registers(playing: sound)
            switch Self.channelKinds[channel] {
            case .pulse:
                break
            case .wave:
                registers.waveTable = waveShapes[Int(channelRegisters.tone & 7)].heights
            case .noise:
                channelRegisters.frequencyIn65536thsOfHz *= Self.noiseClocksPerCycle
            }
            registers.channels[channel] = channelRegisters
            voice.advance(in: sound)
            voices[channel] = voice.isFinished ? nil : voice
        }
        return registers
    }
}
