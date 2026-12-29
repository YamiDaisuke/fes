// Four channels at amplitude 15 and volume 15 sum to ±900, inside −1…1.
let fullScale: Float = 1024

public struct Mixer {
    private var pulse0 = PulseChannel()
    private var pulse1 = PulseChannel()
    private var wave = WaveChannel()
    private var noise = NoiseChannel()

    public init() {}

    public mutating func render(_ registers: APURegisters, into samples: inout [Float], range: Range<Int>, sampleRate: UInt32) {
        let channels = registers.channels
        let steps = channels.map { phaseStep(frequencyIn65536thsOfHz: $0.frequencyIn65536thsOfHz, sampleRate: sampleRate) }
        for index in range {
            let level = pulse0.nextLevel(channels[0], phaseStep: steps[0])
                + pulse1.nextLevel(channels[1], phaseStep: steps[1])
                + wave.nextLevel(channels[2], table: registers.waveTable, phaseStep: steps[2])
                + noise.nextLevel(channels[3], phaseStep: steps[3])
            samples[index] = Float(level) / fullScale
        }
    }
}

private func phaseStep(frequencyIn65536thsOfHz: UInt32, sampleRate: UInt32) -> UInt32 {
    // Saturates so a noise clock above the sample rate shifts once per sample instead of wrapping round to a slow clock.
    UInt32(min((UInt64(frequencyIn65536thsOfHz) << 16) / UInt64(sampleRate), UInt64(UInt32.max)))
}
