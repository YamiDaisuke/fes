import Console
@testable import Storage
import Testing

private func soundLine(header: String = "p 08 00 00", step number: Int = 1, is step: String = "0000000") -> String {
    var steps = Array(repeating: "0000000", count: 32)
    steps[number - 1] = step
    return header + " " + steps.joined(separator: " ")
}

private func refusal(_ text: String) -> String? {
    do {
        _ = try parseSoundEffects(text, file: "sounds.sfx")
        return nil
    } catch {
        return error.description
    }
}

private func refusal(changingLine line: Int, to newLine: String) -> String? {
    var lines = Array(repeating: soundLine(), count: 64)
    lines[line - 1] = newLine
    return refusal(lines.joined(separator: "\n") + "\n")
}

@Test func soundEffectsSurviveARoundTripThroughTheirText() throws {
    let soundEffects = sampleSoundEffects()
    #expect(try parseSoundEffects(soundEffectsText(soundEffects), file: "sounds.sfx") == soundEffects)
}

@Test func soundEffectIsWrittenAsItsKindSpeedAndLoopThenItsSteps() {
    var soundEffects = APU().soundEffects
    soundEffects[2].kind = .wave
    soundEffects[2].ticksPerStep = 10
    soundEffects[2].loopStart = 4
    soundEffects[2].loopEnd = 32
    soundEffects[2].steps[1] = SoundEffect.Step(note: 95, tone: 6, volume: 12, effect: .arpeggio, parameter: 0x4b)
    let lines = soundEffectsText(soundEffects).split(separator: "\n")
    #expect(lines.count == 64)
    #expect(lines[0] == soundLine())
    #expect(lines[2] == soundLine(header: "w 0a 04 20", step: 2, is: "5f6c34b"))
}

@Test(arguments: [
    ("p 08 00", "expected 36 fields (kind, speed, loop start, loop end and 32 steps), found 35"),
    ("p 08 00 00 0000000", "expected 36 fields (kind, speed, loop start, loop end and 32 steps), found 37"),
    ("x 08 00 00", "expected a kind p, w or n, found x"),
    ("P 08 00 00", "expected a kind p, w or n, found P"),
    ("p 00 00 00", "expected a speed 01–ff, found 00"),
    ("p 8 00 00", "expected a speed 01–ff, found 8"),
    ("p 08 20 00", "expected a loop start 00–1f, found 20"),
    ("p 08 00 21", "expected a loop end 00–20, found 21"),
])
func badHeaderIsRefusedNamingItsLine(header: String, reason: String) {
    #expect(refusal(changingLine: 3, to: soundLine(header: header)) == "sounds.sfx line 3: \(reason)")
}

@Test(arguments: [
    ("p", "000000", "expected 7 hex digits (note, tone, volume, effect and parameter), found 000000"),
    ("p", "00000000", "expected 7 hex digits (note, tone, volume, effect and parameter), found 00000000"),
    ("p", "00000g0", "expected 7 hex digits (note, tone, volume, effect and parameter), found 00000g0"),
    ("p", "6000000", "note 60; notes are 00–5f"),
    ("p", "0040000", "tone 4 on a pulse sound; pulse tones are 0–3"),
    ("w", "0080000", "tone 8 on a wave sound; wave tones are 0–7"),
    ("n", "0020000", "tone 2 on a noise sound; noise tones are 0–1"),
    ("p", "0000600", "effect 6; effects are 0–5"),
])
func badStepIsRefusedNamingItsPlaceInTheLine(kind: String, step: String, reason: String) {
    let line = soundLine(header: "\(kind) 08 00 00", step: 7, is: step)
    #expect(refusal(changingLine: 3, to: line) == "sounds.sfx line 3: step 7: \(reason)")
}

@Test func missingOrExtraSoundEffectIsRefused() {
    let line = soundLine() + "\n"
    #expect(refusal(String(repeating: line, count: 63)) == "sounds.sfx line 64: expected 64 lines, found 63")
    #expect(refusal(String(repeating: line, count: 65)) == "sounds.sfx line 65: expected 64 lines, found 65")
}

@Test func loneCarriageReturnBetweenSoundEffectsIsRefusedNamingItsLine() {
    #expect(
        refusal(changingLine: 2, to: soundLine() + "\r" + soundLine())
            == "sounds.sfx line 2: found \\r alone; lines end with \\n or \\r\\n")
}
