import Synth
import Testing

private let long: UInt8 = 0
private let short: UInt8 = 1

@Test func shortNoiseRepeatsEvery127ClocksAndTakesBothLevels() {
    let rendered = samples(of: solo(channel: 3, hz: 24_000, tone: short), count: 508)

    #expect(rendered[0..<254] == rendered[254..<508])
    #expect(Set(rendered) == [Float(225) / 1024, Float(-225) / 1024])
}

@Test func longNoiseRepeatsEvery32767ClocksAndNotEvery127() {
    let window = 2 * 32_767
    let rendered = samples(of: solo(channel: 3, hz: 24_000, tone: long), count: 2 * window)

    #expect(rendered[0..<window] == rendered[window..<(2 * window)])
    #expect(rendered[0..<window] != rendered[254..<(254 + window)])
}

@Test(arguments: [(long, "noise-12000-long"), (short, "noise-12000-short")])
func noiseAt12000HzMatchesItsGolden(tone: UInt8, golden: String) throws {
    try expectSamplesMatchGolden(samples(of: solo(channel: 3, hz: 12_000, tone: tone), count: 4_800), named: golden)
}
