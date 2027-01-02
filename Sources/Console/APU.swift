import Synth

public struct APU {
    public static let channelKinds: [ChannelKind] = [.pulse, .pulse, .wave, .noise]
    public static let soundEffectCount = 64
    public static let musicPatternCount = 64
    // The largest power of two that keeps B8's clock inside the frequency register.
    private static let noiseClocksPerCycle: UInt32 = 8

    public var soundEffects = [SoundEffect](repeating: SoundEffect(), count: soundEffectCount)
    public var waveShapes = WaveShape.defaults
    public var musicPatterns = [MusicPattern](repeating: MusicPattern(), count: musicPatternCount)
    private var voices = [Voice?](repeating: nil, count: channelKinds.count)
    private var olderPulseChannel = 0
    private var song: Song?

    public init() {}

    public mutating func play(soundEffect: Int) {
        play(soundEffect: soundEffect, on: channel(for: soundEffects[soundEffect].kind))
    }

    public mutating func play(soundEffect: Int, on channel: Int) {
        voices[channel] = Voice(soundEffect: soundEffect)
        if Self.channelKinds[channel] == .pulse { olderPulseChannel = 1 - channel }
    }

    public mutating func stop(channel: Int) {
        voices[channel] = nil
    }

    public func playingStep(on channel: Int) -> Int? {
        voices[channel]?.stepIndex
    }

    public mutating func startMusic(at pattern: Int) {
        song = Song(startedAt: pattern, playing: pattern, of: musicPatterns)
    }

    public mutating func stopMusic() {
        song = nil
    }

    public mutating func tick() -> APURegisters {
        var registers = APURegisters()
        for channel in voices.indices {
            guard let voice = voices[channel] ?? song?.voices[channel] else { continue }
            var channelRegisters = voice.registers(playing: soundEffects[voice.soundEffect])
            switch Self.channelKinds[channel] {
            case .pulse:
                break
            case .wave:
                registers.waveTable = waveShapes[Int(channelRegisters.tone & 7)].heights
            case .noise:
                channelRegisters.frequencyIn65536thsOfHz *= Self.noiseClocksPerCycle
            }
            registers.channels[channel] = channelRegisters
        }
        voices = voices.map { $0?.next(in: soundEffects) }
        song = song?.next(in: musicPatterns, playing: soundEffects)
        return registers
    }

    private func channel(for kind: ChannelKind) -> Int {
        switch kind {
        case .pulse:
            let free = [0, 1].filter { voices[$0] == nil }
            return free.first { song?.voices[$0] == nil } ?? free.first ?? olderPulseChannel
        case .wave:
            return 2
        case .noise:
            return 3
        }
    }
}
