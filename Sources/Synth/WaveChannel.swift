struct WaveChannel {
    private var phase: UInt32 = 0

    mutating func nextLevel(_ registers: ChannelRegisters, table: [UInt8], phaseStep: UInt32) -> Int32 {
        let entry = Int32(min(table[Int(phase >> 27)], 15))
        let amplitude = 2 * entry - maxAmplitude
        phase &+= phaseStep
        return amplitude * registers.clampedVolume
    }
}
