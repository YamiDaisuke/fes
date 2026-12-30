import Synth
import Testing

@Test func registerBytesRoundTripEveryChannelAndTheWaveTable() throws {
    var registers = APURegisters()
    for channel in 0..<4 {
        registers.channels[channel] = ChannelRegisters(
            frequencyIn65536thsOfHz: 0x0102_0304 + UInt32(channel),
            volume: UInt8(5 + channel),
            tone: UInt8(9 + channel)
        )
    }
    registers.waveTable = (0..<32).map { UInt8($0) }

    let bytes = registers.bytes

    #expect(bytes.count == APURegisters.byteCount)
    #expect(try #require(APURegisters(bytes: bytes)) == registers)
}

@Test func registerBytesOfAnyLengthBut56AreRefused() {
    #expect(APURegisters(bytes: [UInt8](repeating: 0, count: 55)) == nil)
    #expect(APURegisters(bytes: [UInt8](repeating: 0, count: 57)) == nil)
}
