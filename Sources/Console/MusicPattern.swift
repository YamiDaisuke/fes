public struct MusicPattern: Equatable, Sendable {
    public var soundEffects = [Int?](repeating: nil, count: APU.channelKinds.count)
    public var startsLoop = false
    public var loopsBack = false
    public var stops = false

    public init() {}

    var isEmpty: Bool { soundEffects.allSatisfy { $0 == nil } }
    var endsSong: Bool { isEmpty || loopsBack || stops }

    func lengthInTicks(playing soundEffects: [SoundEffect]) -> Int {
        let speeds = self.soundEffects.compactMap { $0 }.map { Int(soundEffects[$0].ticksPerStep) }
        return SoundEffect.stepCount * (speeds.max() ?? 0)
    }
}
