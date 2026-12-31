import Console

func musicPatternsText(_ patterns: [MusicPattern]) -> String {
    var text = ""
    for pattern in patterns {
        for number in pattern.soundEffectNumbers {
            text += (number.map { lowercaseHex($0, digits: 2) } ?? "--") + " "
        }
        let flags = (pattern.startsLoop ? 1 : 0) + (pattern.loopsBack ? 2 : 0) + (pattern.stops ? 4 : 0)
        text += "\(flags)\n"
    }
    return text
}

func parseMusicPatterns(
    _ text: String, file: String, soundEffects: [SoundEffect]
) throws(CartFileError) -> [MusicPattern] {
    var patterns: [MusicPattern] = []
    for (index, line) in try textLines(text, count: APU.musicPatternCount, file: file).enumerated() {
        patterns.append(try parseMusicPattern(line, file: file, lineNumber: index + 1, soundEffects: soundEffects))
    }
    return patterns
}

private func parseMusicPattern(
    _ line: Substring, file: String, lineNumber: Int, soundEffects: [SoundEffect]
) throws(CartFileError) -> MusicPattern {
    func refusal(_ reason: String) -> CartFileError {
        CartFileError(file: file, line: lineNumber, reason: reason)
    }
    let fields = try spaceSeparatedFields(
        line, count: APU.channelKinds.count + 1, file: file, lineNumber: lineNumber,
        what: "fields (four sound effects and the flags)")
    var pattern = MusicPattern()
    for (channel, kind) in APU.channelKinds.enumerated() where fields[channel] != "--" {
        let field = fields[channel]
        guard field.count == 2, let number = hexValue(field), number < soundEffects.count else {
            throw refusal("channel \(channel): expected a sound effect 00–3f or --, found \(field)")
        }
        let foundKind = soundEffects[number].kind
        guard foundKind == kind else {
            throw refusal("channel \(channel): sound effect \(field) is \(foundKind); this channel plays \(kind)")
        }
        pattern.soundEffectNumbers[channel] = number
    }
    let flagsField = fields[APU.channelKinds.count]
    guard flagsField.count == 1, let flags = hexValue(flagsField), flags <= 7 else {
        throw refusal("expected flags 0–7, found \(flagsField)")
    }
    pattern.startsLoop = flags & 1 != 0
    pattern.loopsBack = flags & 2 != 0
    pattern.stops = flags & 4 != 0
    return pattern
}
