import Console

private let kinds: [(letter: Substring, kind: ChannelKind)] = [("p", .pulse), ("w", .wave), ("n", .noise)]
private let fieldsBeforeSteps = 4

func soundEffectsText(_ soundEffects: [SoundEffect]) -> String {
    var bytes: [UInt8] = []
    for soundEffect in soundEffects {
        bytes += kinds.first { $0.kind == soundEffect.kind }!.letter.utf8
        for value in [soundEffect.ticksPerStep, soundEffect.loopStart, soundEffect.loopEnd] {
            bytes.append(UInt8(ascii: " "))
            appendHex(Int(value), digits: 2, to: &bytes)
        }
        for step in soundEffect.steps {
            bytes.append(UInt8(ascii: " "))
            appendHex(Int(step.note), digits: 2, to: &bytes)
            appendHex(Int(step.tone), digits: 1, to: &bytes)
            appendHex(Int(step.volume), digits: 1, to: &bytes)
            appendHex(Int(step.effect.rawValue), digits: 1, to: &bytes)
            appendHex(Int(step.parameter), digits: 2, to: &bytes)
        }
        bytes.append(UInt8(ascii: "\n"))
    }
    return String(decoding: bytes, as: UTF8.self)
}

private func appendHex(_ value: Int, digits: Int, to bytes: inout [UInt8]) {
    for digit in (0..<digits).reversed() {
        bytes.append(hexDigits[value >> (4 * digit) & 0xF])
    }
}

func parseSoundEffects(_ text: String, file: String) throws(CartFileError) -> [SoundEffect] {
    var soundEffects: [SoundEffect] = []
    for (index, line) in try textLines(text, count: APU.soundEffectCount, file: file).enumerated() {
        soundEffects.append(try parseSoundEffect(line, file: file, lineNumber: index + 1))
    }
    return soundEffects
}

private func parseSoundEffect(_ line: Substring, file: String, lineNumber: Int) throws(CartFileError) -> SoundEffect {
    func refusal(_ reason: String) -> CartFileError {
        CartFileError(file: file, line: lineNumber, reason: reason)
    }
    let fields = try spaceSeparatedFields(
        line, count: fieldsBeforeSteps + SoundEffect.stepCount, file: file, lineNumber: lineNumber,
        what: "fields (kind, speed, loop start, loop end and \(SoundEffect.stepCount) steps)")
    guard let kind = kinds.first(where: { $0.letter == fields[0] })?.kind else {
        throw refusal("expected a kind p, w or n, found \(fields[0])")
    }
    guard let speed = hexByte(fields[1], in: 0x01...0xff) else {
        throw refusal("expected a speed 01–ff, found \(fields[1])")
    }
    guard let loopStart = hexByte(fields[2], in: 0x00...0x1f) else {
        throw refusal("expected a loop start 00–1f, found \(fields[2])")
    }
    guard let loopEnd = hexByte(fields[3], in: 0x00...0x20) else {
        throw refusal("expected a loop end 00–20, found \(fields[3])")
    }
    var soundEffect = SoundEffect()
    soundEffect.kind = kind
    soundEffect.ticksPerStep = speed
    soundEffect.loopStart = loopStart
    soundEffect.loopEnd = loopEnd
    for (index, field) in fields.dropFirst(fieldsBeforeSteps).enumerated() {
        soundEffect.steps[index] = try parseStep(
            field, kind: kind, file: file, lineNumber: lineNumber, stepNumber: index + 1)
    }
    return soundEffect
}

private func hexByte(_ text: Substring, in allowed: ClosedRange<Int>) -> UInt8? {
    guard text.count == 2, let value = hexValue(text), allowed.contains(value) else { return nil }
    return UInt8(value)
}

private func parseStep(
    _ text: Substring, kind: ChannelKind, file: String, lineNumber: Int, stepNumber: Int
) throws(CartFileError) -> SoundEffect.Step {
    func refusal(_ reason: String) -> CartFileError {
        CartFileError(file: file, line: lineNumber, reason: "step \(stepNumber): \(reason)")
    }
    guard text.count == 7, let digits = hexValue(text) else {
        throw refusal("expected 7 hex digits (note, tone, volume, effect and parameter), found \(text)")
    }
    let note = digits >> 20
    let tone = digits >> 16 & 0xF
    let volume = digits >> 12 & 0xF
    let effectNumber = digits >> 8 & 0xF
    let parameter = digits & 0xFF
    guard note <= highestNote else {
        throw refusal("note \(text.prefix(2)); notes are 00–5f")
    }
    guard tone <= highestTone(of: kind) else {
        throw refusal(
            "tone \(lowercaseHex(tone, digits: 1)) on a \(kind) sound; \(kind) tones are 0–\(highestTone(of: kind))")
    }
    guard let effect = SoundEffect.Effect(rawValue: UInt8(effectNumber)) else {
        throw refusal("effect \(lowercaseHex(effectNumber, digits: 1)); effects are 0–5")
    }
    return SoundEffect.Step(
        note: UInt8(note), tone: UInt8(tone), volume: UInt8(volume), effect: effect, parameter: UInt8(parameter))
}

private func highestTone(of kind: ChannelKind) -> Int {
    switch kind {
    case .pulse: 3
    case .wave: WaveShape.defaults.count - 1
    case .noise: 1
    }
}
