import Synth
import Testing

private let halfDuty: UInt8 = 2
private let quarterDuty: UInt8 = 1

private func pulse(hz: UInt32, volume: UInt8 = 15, tone: UInt8 = halfDuty, count: Int) -> [Float] {
    samples(of: solo(channel: 0, hz: hz, volume: volume, tone: tone), count: count)
}

private func cycleStarts(_ samples: [Float]) -> [Int] {
    [0] + samples.indices.dropFirst().filter { samples[$0 - 1] < 0 && samples[$0] > 0 }
}

@Test func a750HzHalfDutyPulseIs32SamplesHighThen32LowAndStarts750CyclesInOneSecond() {
    let samples = pulse(hz: 750, count: 48_000)

    #expect(samples[0..<32].allSatisfy { $0 == Float(225) / 1024 })
    #expect(samples[32..<64].allSatisfy { $0 == Float(-225) / 1024 })
    #expect(cycleStarts(samples).count == 750)
}

@Test func a1000HzPulseStartsIts1000thCycleWithinOneSampleOf47952() throws {
    let samples = pulse(hz: 1000, count: 48_000)

    let thousandthStart = try #require(cycleStarts(samples).dropFirst(999).first)
    #expect(abs(thousandthStart - 47_952) <= 1)
}

@Test func volumeZeroRendersExactZeros() {
    let samples = pulse(hz: 440, volume: 0, count: 1_000)

    #expect(samples.allSatisfy { $0 == 0 })
}

@Test func aQuarterDutyIsHigh16OfEvery64Samples() {
    let samples = pulse(hz: 750, tone: quarterDuty, count: 640)

    for cycle in stride(from: 0, to: 640, by: 64) {
        #expect(samples[cycle..<(cycle + 16)].allSatisfy { $0 > 0 })
        #expect(samples[(cycle + 16)..<(cycle + 64)].allSatisfy { $0 < 0 })
    }
}

@Test func volumeAbove15RendersAt225Over1024() {
    let samples = pulse(hz: 750, volume: 255, count: 1)

    #expect(samples == [Float(225) / 1024])
}

@Test(arguments: [(UInt8(0), "pulse-440-duty-12"), (1, "pulse-440-duty-25"), (2, "pulse-440-duty-50"), (3, "pulse-440-duty-75")])
func a440HzPulseAtFullVolumeMatchesItsGoldenAtEachDuty(tone: UInt8, golden: String) throws {
    try expectSamplesMatchGolden(pulse(hz: 440, tone: tone, count: 4_800), named: golden)
}
