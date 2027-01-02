import Console

extension Cart {
    // music.song is written twice so that a Save cut off between any two files leaves a cart that opens: docs/decisions/083-making-music.md.
    public func filesInSavingOrder(overSoundEffects savedText: String?) -> [(name: String, text: String)] {
        let savedSoundEffects = savedText.flatMap { try? parseSoundEffects($0, file: "sounds.sfx") } ?? []
        let musicForOldAndNewSounds = musicPatterns.map { $0.keepingSlots(thatFit: savedSoundEffects) }
        let files = files
        let otherFileNames = fileNames.filter { !["sounds.sfx", "music.song", "cart.json"].contains($0) }
        return [("music.song", musicPatternsText(musicForOldAndNewSounds))]
            + (["sounds.sfx", "music.song"] + otherFileNames + ["cart.json"]).map { ($0, files[$0]!) }
    }
}

extension MusicPattern {
    fileprivate func keepingSlots(thatFit soundEffects: [SoundEffect]) -> MusicPattern {
        var pattern = self
        for (channel, kind) in APU.channelKinds.enumerated() {
            if let number = soundEffectNumbers[channel], !soundEffects.indices.contains(number) || soundEffects[number].kind != kind {
                pattern.soundEffectNumbers[channel] = nil
            }
        }
        return pattern
    }
}
