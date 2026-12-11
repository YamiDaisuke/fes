struct NoiseChannel {
    private var phase: UInt32 = 0
    private var longShiftRegister: UInt16 = 0x7FFF
    private var shortShiftRegister: UInt16 = 0x7F

    mutating func nextLevel(_ registers: ChannelRegisters, phaseStep: UInt32) -> Int32 {
        let isShort = registers.tone & 1 == 1
        let register = isShort ? shortShiftRegister : longShiftRegister
        let amplitude = register & 1 == 1 ? maxAmplitude : -maxAmplitude
        let (nextPhase, wrapped) = phase.addingReportingOverflow(phaseStep)
        phase = nextPhase
        if wrapped {
            if isShort {
                shortShiftRegister = shifted(shortShiftRegister, width: 7)
            } else {
                longShiftRegister = shifted(longShiftRegister, width: 15)
            }
        }
        return amplitude * registers.clampedVolume
    }

    // Taps on bits 0 and 1 give the longest cycle at both widths: 32,767 steps at 15 bits, 127 at 7.
    private func shifted(_ register: UInt16, width: UInt16) -> UInt16 {
        let feedback = (register ^ register >> 1) & 1
        return register >> 1 | feedback << (width - 1)
    }
}
