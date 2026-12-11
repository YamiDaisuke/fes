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

let maxAmplitude: Int32 = 15

struct PulseChannel {
    private var phase: UInt32 = 0

    mutating func nextLevel(_ registers: ChannelRegisters, phaseStep: UInt32) -> Int32 {
        let duty = Duty(rawValue: registers.tone & 3)!
        let amplitude = phase < duty.highPhaseLimit ? maxAmplitude : -maxAmplitude
        phase &+= phaseStep
        return amplitude * registers.clampedVolume
    }
}
