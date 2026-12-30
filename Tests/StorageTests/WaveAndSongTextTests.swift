import Console
@testable import Storage
import Testing

private let waves = waveShapesText(WaveShape.defaults)
private let song = musicPatternsText(APU().musicPatterns)

private func parseSong(_ text: String) throws(CartFileError) -> [MusicPattern] {
    try parseMusicPatterns(text, file: "music.song", soundEffects: sampleSoundEffects())
}

private func wavesRefusal(_ text: String) -> String? {
    do {
        _ = try parseWaveShapes(text, file: "waves.hex")
        return nil
    } catch {
        return error.description
    }
}

private func songRefusal(_ text: String) -> String? {
    do {
        _ = try parseSong(text)
        return nil
    } catch {
        return error.description
    }
}

private func changing(_ text: String, line: Int, to newLine: String) -> String {
    var lines = text.split(separator: "\n")
    lines[line - 1] = Substring(newLine)
    return lines.joined(separator: "\n") + "\n"
}

@Test func waveShapesAndMusicSurviveARoundTripThroughTheirText() throws {
    #expect(try parseWaveShapes(waveShapesText(sampleWaveShapes()), file: "waves.hex") == sampleWaveShapes())
    #expect(try parseSong(musicPatternsText(sampleMusicPatterns())) == sampleMusicPatterns())
}

@Test func waveShapeIsWrittenWithItsFirstHeightFirst() {
    let lines = waves.split(separator: "\n")
    #expect(lines.count == 8)
    #expect(lines[1] == "00112233445566778899aabbccddeeff")
}

@Test func musicPatternIsWrittenAsItsSoundEffectsThenItsFlags() {
    var patterns = APU().musicPatterns
    patterns[1].soundEffectNumbers = [63, nil, 10, nil]
    patterns[1].startsLoop = true
    patterns[2].loopsBack = true
    patterns[3].stops = true
    let lines = musicPatternsText(patterns).split(separator: "\n")
    #expect(lines.count == 64)
    #expect(lines[0...3] == ["-- -- -- -- 0", "3f -- 0a -- 1", "-- -- -- -- 2", "-- -- -- -- 4"])
}

@Test(arguments: [
    (String(repeating: "0", count: 31), "expected 32 hex digits, found 31"),
    (String(repeating: "0", count: 33), "expected 32 hex digits, found 33"),
    (String(repeating: "0", count: 31) + "g", "column 32: expected a height 0–f, found g"),
    ("\u{FF11}" + String(repeating: "0", count: 31), "column 1: expected a height 0–f, found \u{FF11}"),
])
func badWaveShapeIsRefusedNamingItsLine(shape: String, reason: String) {
    #expect(wavesRefusal(changing(waves, line: 8, to: shape)) == "waves.hex line 8: \(reason)")
}

@Test(arguments: [
    ("-- -- -- 0", "expected 5 fields (four sound effects and the flags), found 4"),
    ("40 -- -- -- 0", "channel 0: expected a sound effect 00–3f or --, found 40"),
    ("- -- -- -- 0", "channel 0: expected a sound effect 00–3f or --, found -"),
    ("-- 0 -- -- 0", "channel 1: expected a sound effect 00–3f or --, found 0"),
    ("-- 01 -- -- 0", "channel 1: sound effect 01 is wave; this channel plays pulse"),
    ("-- -- 02 -- 0", "channel 2: sound effect 02 is pulse; this channel plays wave"),
    ("-- -- -- 01 0", "channel 3: sound effect 01 is wave; this channel plays noise"),
    ("-- -- -- -- 8", "expected flags 0–7, found 8"),
    ("-- -- -- -- 00", "expected flags 0–7, found 00"),
])
func badMusicPatternIsRefusedNamingItsLine(pattern: String, reason: String) {
    #expect(songRefusal(changing(song, line: 4, to: pattern)) == "music.song line 4: \(reason)")
}

@Test func missingOrExtraWaveShapeOrPatternIsRefused() {
    let shape = String(repeating: "0", count: 32) + "\n"
    #expect(wavesRefusal(String(repeating: shape, count: 7)) == "waves.hex line 8: expected 8 lines, found 7")
    #expect(wavesRefusal(String(repeating: shape, count: 9)) == "waves.hex line 9: expected 8 lines, found 9")
    let pattern = "-- -- -- -- 0\n"
    #expect(songRefusal(String(repeating: pattern, count: 63)) == "music.song line 64: expected 64 lines, found 63")
    #expect(songRefusal(String(repeating: pattern, count: 65)) == "music.song line 65: expected 64 lines, found 65")
}
