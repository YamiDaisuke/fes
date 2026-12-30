import Synth
import Testing

private let sampleRate: UInt32 = 48_000
private let samplesPerFrame = 800
private let quantum = 128

// The wave channel at 0 Hz stays on one table entry, so each frame's volume shows as a constant sample value.
private func steadyLevel(volume: UInt8) -> APURegisters {
    var registers = solo(channel: 2, hz: 0, volume: volume)
    registers.waveTable = [UInt8](repeating: 15, count: 32)
    return registers
}

private func sampleValue(volume: Int) -> Float { Float(15 * volume) / 1024 }

private struct Timeline {
    var player = FramePlayer()
    var samples: [Float] = []

    mutating func render(untilSample end: Int) {
        while samples.count < end {
            var quantumSamples = [Float](repeating: 0, count: quantum)
            player.render(into: &quantumSamples, sampleRate: sampleRate)
            samples += quantumSamples
        }
    }

    @discardableResult
    mutating func post(frame: Int, volume: Int, atSample sample: Int) -> Int64 {
        render(untilSample: sample)
        return player.receive(frame: UInt32(frame), registers: steadyLevel(volume: UInt8(volume)), sampleRate: sampleRate)
    }

    func start(ofVolume volume: Int) -> Int? { samples.firstIndex(of: sampleValue(volume: volume)) }
}

@Test func framesPostedUnevenlyStartExactlyOneFrameApart() {
    var timeline = Timeline()
    let lateness = [0, 300, 40, 700, 0, 1_300, 500, 90]
    for (frame, late) in lateness.enumerated() {
        timeline.post(frame: frame, volume: frame + 1, atSample: frame * samplesPerFrame + late)
    }
    timeline.render(untilSample: 10 * samplesPerFrame)

    let starts = lateness.indices.map { timeline.start(ofVolume: $0 + 1) }
    #expect(starts == lateness.indices.map { (2 + $0) * samplesPerFrame })
}

@Test func aFrameLaterThanTheDelayStartsAtOnceAndTheNextKeepsItsTime() {
    var timeline = Timeline()
    timeline.post(frame: 0, volume: 1, atSample: 0)
    timeline.post(frame: 1, volume: 2, atSample: 21 * quantum)
    timeline.post(frame: 2, volume: 3, atSample: 22 * quantum)
    timeline.render(untilSample: 5 * samplesPerFrame)

    #expect(timeline.start(ofVolume: 2) == 21 * quantum)
    #expect(timeline.start(ofVolume: 3) == 4 * samplesPerFrame)
}

@Test func theFifthLateFrameInARowGetsTheFullDelayAgain() {
    var timeline = Timeline()
    timeline.post(frame: 0, volume: 1, atSample: 0)
    let lostFrames = 4
    let samplesEarly = (1...6).map { timeline.post(frame: $0, volume: 1, atSample: ($0 + lostFrames) * samplesPerFrame) }

    #expect(samplesEarly.prefix(4).allSatisfy { $0 < 0 })
    #expect(samplesEarly[4] == 1_600)
    #expect(samplesEarly[5] > 0)
}

@Test func aBurstAfterALongGapPlaysOnlyItsNewestFramesSoItAddsNoMoreThanThreeFramesOfDelay() {
    var timeline = Timeline()
    timeline.post(frame: 0, volume: 1, atSample: 0)
    let returnSample = 30 * samplesPerFrame
    let samplesEarly = (1...4).map { timeline.post(frame: $0, volume: $0 + 1, atSample: returnSample) }
    timeline.render(untilSample: returnSample + 4 * samplesPerFrame)

    #expect(samplesEarly == [1_600, 2_400, 1_600, 2_400])
    #expect(timeline.start(ofVolume: 2) == nil)
    #expect(timeline.start(ofVolume: 3) == nil)
    #expect(timeline.start(ofVolume: 4) != nil)
    #expect(timeline.start(ofVolume: 5) != nil)
}

@Test func soundFadesToExactZerosSixFramesAfterTheLastFrameAndTheNextFrameBringsItBack() {
    var timeline = Timeline()
    timeline.post(frame: 0, volume: 15, atSample: 0)
    timeline.render(untilSample: 20 * samplesPerFrame)
    let holdEnd = 8 * samplesPerFrame
    let fade = holdEnd..<(holdEnd + 256)
    #expect(timeline.samples[1_600..<holdEnd].allSatisfy { $0 == sampleValue(volume: 15) })
    #expect(Array(timeline.samples[fade]) == (0..<256).map { sampleValue(volume: 15) * Float(256 - $0) / 256 })
    #expect(timeline.samples[fade.upperBound...].allSatisfy { $0 == 0 })

    let returnSample = timeline.samples.count
    timeline.post(frame: 1, volume: 15, atSample: returnSample)
    timeline.render(untilSample: returnSample + 2_000)
    #expect(timeline.samples[returnSample..<(returnSample + 1_600)].allSatisfy { $0 == 0 })
    #expect(timeline.samples[(returnSample + 1_600)...].allSatisfy { $0 == sampleValue(volume: 15) })
}
