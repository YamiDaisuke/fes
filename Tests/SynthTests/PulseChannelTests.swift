import Synth
import Testing

private func renderedSamples(hz: UInt32, volume: UInt8 = 15, duty: Duty = .half, count: Int) -> [Float] {
    var channel = PulseChannel()
    channel.frequencyIn65536thsOfHz = hz << 16
    channel.volume = volume
    channel.duty = duty
    var samples = [Float](repeating: 0, count: count)
    channel.render(into: &samples, sampleRate: 48_000)
    return samples
}

private func cycleStarts(_ samples: [Float]) -> [Int] {
    [0] + samples.indices.dropFirst().filter { samples[$0 - 1] < 0 && samples[$0] > 0 }
}

@Test func a750HzHalfDutyPulseIs32SamplesHighThen32LowAndStarts750CyclesInOneSecond() {
    let samples = renderedSamples(hz: 750, count: 48_000)

    #expect(samples[0..<32].allSatisfy { $0 == 15 / 64 })
    #expect(samples[32..<64].allSatisfy { $0 == -15 / 64 })
    #expect(cycleStarts(samples).count == 750)
}

@Test func a1000HzPulseStartsIts1000thCycleWithinOneSampleOf47952() throws {
    let samples = renderedSamples(hz: 1000, count: 48_000)

    let thousandthStart = try #require(cycleStarts(samples).dropFirst(999).first)
    #expect(abs(thousandthStart - 47_952) <= 1)
}

@Test func volumeZeroRendersExactZeros() {
    let samples = renderedSamples(hz: 440, volume: 0, count: 1_000)

    #expect(samples.allSatisfy { $0 == 0 })
}

@Test func aQuarterDutyIsHigh16OfEvery64Samples() {
    let samples = renderedSamples(hz: 750, duty: .quarter, count: 640)

    for cycle in stride(from: 0, to: 640, by: 64) {
        #expect(samples[cycle..<(cycle + 16)].allSatisfy { $0 > 0 })
        #expect(samples[(cycle + 16)..<(cycle + 64)].allSatisfy { $0 < 0 })
    }
}

@Test func a440HzHalfDutyPulseAtFullVolumeMatchesItsGolden() throws {
    try expectSamplesMatchGolden(renderedSamples(hz: 440, count: 4_800), named: "pulse-440-duty-50")
}

@Test func volumeAbove15RendersAt15Over64() {
    let samples = renderedSamples(hz: 750, volume: 255, count: 1)

    #expect(samples == [15 / 64])
}
