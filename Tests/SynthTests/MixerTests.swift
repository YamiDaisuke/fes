import Synth
import Testing

private func allFour(waveTable: [UInt8]) -> APURegisters {
    var registers = APURegisters()
    registers.channels = [
        ChannelRegisters(frequencyIn65536thsOfHz: 440 << 16, volume: 15, tone: 2),
        ChannelRegisters(frequencyIn65536thsOfHz: 660 << 16, volume: 15, tone: 1),
        ChannelRegisters(frequencyIn65536thsOfHz: 220 << 16, volume: 15),
        ChannelRegisters(frequencyIn65536thsOfHz: 12_000 << 16, volume: 15, tone: 0),
    ]
    registers.waveTable = waveTable
    return registers
}

@Test func aChannelAtVolumeZeroAddsExactZerosToTheMix() {
    var withSilentChannels = solo(channel: 0, hz: 440)
    withSilentChannels.channels[1] = ChannelRegisters(frequencyIn65536thsOfHz: 660 << 16)
    withSilentChannels.channels[2] = ChannelRegisters(frequencyIn65536thsOfHz: 220 << 16)
    withSilentChannels.channels[3] = ChannelRegisters(frequencyIn65536thsOfHz: 12_000 << 16, tone: 1)
    withSilentChannels.waveTable = [UInt8](repeating: 15, count: 32)

    #expect(samples(of: withSilentChannels, count: 4_800) == samples(of: solo(channel: 0, hz: 440), count: 4_800))
}

@Test func fourChannelsAtFullVolumePeakAt900Over1024AndNeverBeyond() {
    var waveTable = [UInt8](repeating: 0, count: 32)
    waveTable[0] = 15

    let rendered = samples(of: allFour(waveTable: waveTable), count: 48_000)

    #expect(rendered[0] == Float(900) / 1024)
    #expect(rendered.allSatisfy { abs($0) <= Float(900) / 1024 })
}

@Test func allFourChannelsTogetherMatchTheirGolden() throws {
    let rampTable = (0..<32).map { UInt8($0 / 2) }

    try expectSamplesMatchGolden(samples(of: allFour(waveTable: rampTable), count: 4_800), named: "all-four")
}
