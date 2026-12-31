struct Song {
    private let firstPatternIndex: Int
    private let patternIndex: Int
    private var tick = 0
    private(set) var voices: [Voice?]

    init?(startedAt firstPatternIndex: Int, playing patternIndex: Int, of patterns: [MusicPattern]) {
        guard patternIndex < patterns.count, !patterns[patternIndex].isEmpty else { return nil }
        self.firstPatternIndex = firstPatternIndex
        self.patternIndex = patternIndex
        voices = patterns[patternIndex].soundEffectNumbers.map { $0.map(Voice.init) }
    }

    func next(in patterns: [MusicPattern], playing soundEffects: [SoundEffect]) -> Song? {
        let pattern = patterns[patternIndex]
        if tick + 1 < pattern.lengthInTicks(playing: soundEffects) {
            var next = self
            next.tick += 1
            next.voices = voices.map { $0?.next(in: soundEffects) }
            return next
        }
        if pattern.stops { return nil }
        let nextIndex = pattern.loopsBack ? loopStart(in: patterns) : patternIndex + 1
        return Song(startedAt: firstPatternIndex, playing: nextIndex, of: patterns)
    }

    private func loopStart(in patterns: [MusicPattern]) -> Int {
        var index = patternIndex
        while !patterns[index].startsLoop {
            index -= 1
            if index < 0 || patterns[index].endsSong { return firstPatternIndex }
        }
        return index
    }
}
