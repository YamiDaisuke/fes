public enum ChannelKind: String, CaseIterable, Sendable {
    case pulse, wave, noise

    public var highestTone: UInt8 {
        switch self {
        case .pulse: 3
        case .wave: UInt8(WaveShape.defaults.count - 1)
        case .noise: 1
        }
    }
}

public struct SoundEffect: Equatable, Sendable {
    public static let stepCount = 32

    public enum Effect: UInt8, CaseIterable, Sendable {
        case none, slide, vibrato, arpeggio, fadeIn, fadeOut
    }

    public struct Step: Equatable, Sendable {
        public var note: UInt8
        public var tone: UInt8
        public var volume: UInt8
        public var effect: Effect
        public var parameter: UInt8

        public init(
            note: UInt8 = 0, tone: UInt8 = 0, volume: UInt8 = 0, effect: Effect = .none, parameter: UInt8 = 0
        ) {
            self.note = note
            self.tone = tone
            self.volume = volume
            self.effect = effect
            self.parameter = parameter
        }
    }

    public var kind = ChannelKind.pulse
    public var ticksPerStep: UInt8 = 8
    public var loopStart: UInt8 = 0
    public var loopEnd: UInt8 = 0
    public var steps = [Step](repeating: Step(), count: stepCount)

    public init() {}

    public var loops: Bool { loopEnd > loopStart }
}
