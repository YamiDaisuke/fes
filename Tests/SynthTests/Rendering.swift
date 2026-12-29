import Synth

func samples(of registers: APURegisters, count: Int) -> [Float] {
    var mixer = Mixer()
    var samples = [Float](repeating: 0, count: count)
    mixer.render(registers, into: &samples, range: samples.indices, sampleRate: 48_000)
    return samples
}

func solo(channel: Int, hz: UInt32, volume: UInt8 = 15, tone: UInt8 = 0) -> APURegisters {
    var registers = APURegisters()
    registers.channels[channel] = ChannelRegisters(frequencyIn65536thsOfHz: hz << 16, volume: volume, tone: tone)
    return registers
}
