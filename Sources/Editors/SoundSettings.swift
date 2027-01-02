import Console
import Storage

public let speedStops: [UInt8] =
    Array(1...32)
    + Array(stride(from: 34, through: 64, by: 2))
    + Array(stride(from: 72, through: 128, by: 8))
    + Array(stride(from: 144, through: 240, by: 16))
    + [255]

public func speedStop(nearest ticksPerStep: UInt8) -> Int {
    func distance(to stop: Int) -> Int { abs(Int(speedStops[stop]) - Int(ticksPerStep)) }
    return speedStops.indices.min { distance(to: $0) < distance(to: $1) }!
}

extension SoundEffect {
    public mutating func changeKind(to newKind: ChannelKind) {
        kind = newKind
        for index in steps.indices {
            steps[index].tone = min(steps[index].tone, newKind.highestTone)
        }
    }
}

extension Cart {
    public func firstPattern(playing soundEffect: Int) -> Int? {
        musicPatterns.firstIndex { $0.soundEffectNumbers.contains(soundEffect) }
    }

    public func soundEffectCount(hearingWave wave: Int) -> Int {
        soundEffects.count { soundEffect in
            soundEffect.kind == .wave && soundEffect.steps.contains { $0.volume > 0 && $0.tone == wave }
        }
    }
}
