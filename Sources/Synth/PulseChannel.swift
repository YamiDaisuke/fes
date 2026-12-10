public enum Duty: UInt8 {
    case eighth, quarter, half, threeQuarters

    var highPhaseLimit: UInt32 {
        switch self {
        case .eighth: 1 << 29
        case .quarter: 1 << 30
        case .half: 1 << 31
        case .threeQuarters: 3 << 30
        }
    }
}

// Four channels at ±15 (T68) must mix inside −1…1.
let levelsPerUnit: Float = 64

public struct PulseChannel {
    public var frequencyIn65536thsOfHz: UInt32 = 0
    public var volume: UInt8 = 0
    public var duty: Duty = .half
    private var phase: UInt32 = 0

    public init() {}

    public mutating func render(into samples: inout [Float], sampleRate: UInt32) {
        let step = UInt32(truncatingIfNeeded: (UInt64(frequencyIn65536thsOfHz) << 16) / UInt64(sampleRate))
        let high = Float(min(volume, 15)) / levelsPerUnit
        for index in samples.indices {
            samples[index] = phase < duty.highPhaseLimit ? high : -high
            phase &+= step
        }
    }
}
