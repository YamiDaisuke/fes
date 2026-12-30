let framesPerSecond: Int64 = 60
// One frame covers a skipped display refresh, the other a 30 Hz display's pairs of frames (decision 073).
let framesOfDelay: Int64 = 2
let mostFramesAhead: Int64 = 3
// boot.js catches up with at most 4 frames, so a fifth late one in a row means the page has lost time for good.
let lateFramesThatMoveTheAnchor = 5

struct FrameQueue {
    private struct Anchor {
        var frame: UInt32
        var startSample: Int64
    }

    private struct QueuedFrame {
        var startSample: Int64
        var registers: APURegisters
    }

    private var anchor: Anchor?
    private var queuedFrames: [QueuedFrame] = []
    private var lateFramesInARow = 0

    var nextStartSample: Int64? { queuedFrames.first?.startSample }

    mutating func add(frame: UInt32, registers: APURegisters, at now: Int64, sampleRate: UInt32) -> Int64 {
        let planned = startSample(of: frame, sampleRate: sampleRate)
        if let planned, planned < now {
            lateFramesInARow += 1
        } else {
            lateFramesInARow = 0
        }
        let latestStart = now + mostFramesAhead * Int64(sampleRate) / framesPerSecond
        let start: Int64
        if let planned, planned <= latestStart, lateFramesInARow < lateFramesThatMoveTheAnchor {
            start = planned
        } else {
            clear()
            start = now + framesOfDelay * Int64(sampleRate) / framesPerSecond
            anchor = Anchor(frame: frame, startSample: start)
        }
        queuedFrames.append(QueuedFrame(startSample: start, registers: registers))
        return start - now
    }

    mutating func takeNewestFrame(dueAt now: Int64) -> APURegisters? {
        var newest: APURegisters?
        while let next = queuedFrames.first, next.startSample <= now {
            newest = queuedFrames.removeFirst().registers
        }
        return newest
    }

    mutating func clear() {
        anchor = nil
        queuedFrames.removeAll()
        lateFramesInARow = 0
    }

    private func startSample(of frame: UInt32, sampleRate: UInt32) -> Int64? {
        guard let anchor else { return nil }
        return anchor.startSample + (Int64(frame) - Int64(anchor.frame)) * Int64(sampleRate) / framesPerSecond
    }
}
