let framesHeldBeforeSilence: Int64 = 6
// A power of two, so the faded samples stay exact and native and wasm agree.
let fadeLength = 256

public struct FramePlayer {
    private var queue = FrameQueue()
    private var mixer = Mixer()
    private var registers = APURegisters()
    private var now: Int64 = 0
    private var lastFrameStart: Int64 = 0
    private var isFading = false
    private var fadeSamplesLeft = fadeLength

    public init() {}

    public mutating func receive(frame: UInt32, registers: APURegisters, sampleRate: UInt32) -> Int64 {
        queue.add(frame: frame, registers: registers, at: now, sampleRate: sampleRate)
    }

    public mutating func render(into samples: inout [Float], sampleRate: UInt32) {
        var index = 0
        while index < samples.count {
            startDueFrame()
            fadeIfFramesStopped(sampleRate: sampleRate)
            let untilNextFrame = queue.nextStartSample.map { Int($0 - now) } ?? samples.count
            let range = index..<min(index + untilNextFrame, samples.count)
            mixer.render(registers, into: &samples, range: range, sampleRate: sampleRate)
            if isFading { fade(&samples, range: range) }
            now += Int64(range.count)
            index = range.upperBound
        }
    }

    private mutating func startDueFrame() {
        guard let due = queue.takeNewestFrame(dueAt: now) else { return }
        registers = due
        lastFrameStart = now
        isFading = false
        fadeSamplesLeft = fadeLength
    }

    private mutating func fadeIfFramesStopped(sampleRate: UInt32) {
        let silentFrom = lastFrameStart + framesHeldBeforeSilence * Int64(sampleRate) / framesPerSecond
        guard !isFading, queue.nextStartSample == nil, now >= silentFrom else { return }
        isFading = true
        queue.clear()
    }

    private mutating func fade(_ samples: inout [Float], range: Range<Int>) {
        for index in range {
            samples[index] *= Float(fadeSamplesLeft) / Float(fadeLength)
            fadeSamplesLeft = max(0, fadeSamplesLeft - 1)
        }
    }
}
