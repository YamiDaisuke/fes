import Synth
import Testing

@Test func a1500HzWavePlaysIts32TableEntriesOnePerSampleInOrder() {
    var registers = solo(channel: 2, hz: 1_500)
    registers.waveTable = (0..<32).map { UInt8($0 / 2) }

    let rendered = samples(of: registers, count: 64)

    let expected = (0..<64).map { (i: Int) -> Float in
        let entry = (i % 32) / 2
        return Float((2 * entry - 15) * 15) / 1024
    }
    #expect(rendered == expected)
}

@Test func aTableEntryAbove15PlaysAs15() {
    var registers = solo(channel: 2, hz: 1_500)
    registers.waveTable[0] = 255

    #expect(samples(of: registers, count: 1) == [Float(225) / 1024])
}
