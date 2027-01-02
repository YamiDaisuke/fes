import Console
import Storage
import Testing

private func lines(_ text: String?) -> [Substring] {
    text!.split(separator: "\n")
}

private func refusal(_ files: [String: String]) -> String? {
    do {
        _ = try Cart(files: files)
        return nil
    } catch {
        return error.description
    }
}

private func refusal(
    changing file: String, line: Int, to newLine: String, in files: [String: String] = sampleCart().files
) -> String? {
    var files = files
    var fileLines = lines(files[file]).map(String.init)
    fileLines[line - 1] = newLine
    files[file] = fileLines.joined(separator: "\n") + "\n"
    return refusal(files)
}

private func refusal(cartJSON: String) -> String? {
    var files = sampleCart().files
    files["cart.json"] = cartJSON
    return refusal(files)
}

@Test func cartSurvivesARoundTripThroughItsFiles() throws {
    let cart = sampleCart()
    #expect(try Cart(files: cart.files) == cart)
}

@Test func tilePixelSitsAtItsTileGridPositionInTheSheet() {
    var cart = sampleCart()
    cart.backgroundTiles.setPixel(tile: 18, x: 1, y: 0, color: 5)
    let sheet = lines(cart.files["background.tiles"])
    #expect(sheet.count == 128)
    #expect(Array(sheet[8])[17] == "5")
    #expect(Array(sheet[17])[8] == "0")
}

@Test func mapCellIsWrittenAsTileThenPaletteThenFlipInItsRowAndColumn() {
    var cart = sampleCart()
    cart.backMap[column: 3, row: 1] = Tilemap.Cell(
        tile: 26, palette: 3, isFlippedHorizontally: true, isFlippedVertically: true)
    cart.backMap[column: 4, row: 1] = Tilemap.Cell(tile: 26, palette: 3, isFlippedHorizontally: true)
    cart.backMap[column: 5, row: 1] = Tilemap.Cell(tile: 26, palette: 3, isFlippedVertically: true)
    let map = lines(cart.files["back.map"])
    #expect(map[1].split(separator: " ")[3...5] == ["1a33", "1a31", "1a32"])
    #expect(map[0].split(separator: " ")[3] == "0000")
}

@Test func paletteLineNineIsSpritePaletteZero() {
    var cart = sampleCart()
    cart.spritePalettes.setMainPaletteIndex(43, palette: 0, index: 1)
    let palettes = lines(cart.files["palettes.pal"])
    #expect(palettes[0] == "00 01 02 03 04 05 06 07")
    #expect(palettes[8] == "00 2b 02 03 04 05 06 07")
}

@Test func crlfAndUppercaseHexLoadTheSameAsLfAndLowercase() throws {
    let cart = sampleCart()
    var files = cart.files
    for name in ["background.tiles", "sprites.tiles", "main-palette.hex", "palettes.pal", "back.map", "front.map", "window.map", "waves.hex", "music.song"] {
        files[name] = files[name]!.uppercased().replacing("\n", with: "\r\n")
    }
    files["sounds.sfx"] = files["sounds.sfx"]!.uppercased().replacing("\n", with: "\r\n")
        .replacing("P", with: "p").replacing("W", with: "w").replacing("N", with: "n")
    files["cart.json"] = cart.files["cart.json"]!.replacing("\n", with: "\r\n")
    #expect(try Cart(files: files) == cart)
}

@Test func mainLuaLineEndingsAreReadAsLFSoTheEditorTextMatchesTheLoadedCart() throws {
    var files = sampleCart().files
    files["main.lua"] = "a = 1\r\nb = 2\rc = 3\n\r\n\r\r"
    #expect(try Cart(files: files).codeFiles[0].text == "a = 1\nb = 2\nc = 3\n\n\n\n")
}

@Test func malformedGridFilesAreRefusedNamingTheFileAndLine() {
    let digits = String(repeating: "0", count: 128)
    #expect(
        refusal(changing: "background.tiles", line: 5, to: "008" + digits.dropFirst(3))
            == "background.tiles line 5: column 3: expected a color 0–7, found 8")
    #expect(
        refusal(changing: "background.tiles", line: 2, to: String(digits.dropFirst()))
            == "background.tiles line 2: expected 128 digits, found 127")
    let formatFour = formatFourFiles(of: sampleCart())
    #expect(
        refusal(changing: "map.map", line: 4, to: "zz3" + String(repeating: " 000", count: 31), in: formatFour)
            == "map.map line 4: cell 1: expected two hex digits of tile and a palette 0–7, found zz3")
    #expect(
        refusal(changing: "map.map", line: 4, to: "000" + String(repeating: " 000", count: 30), in: formatFour)
            == "map.map line 4: expected 32 cells, found 31")
    #expect(
        refusal(changing: "palettes.pal", line: 3, to: "40 01 02 03 04 05 06 07")
            == "palettes.pal line 3: entry 1: expected a main palette index 00–3f, found 40")

    var files = sampleCart().files
    files["sprites.tiles"] = lines(files["sprites.tiles"]).dropLast().joined(separator: "\n") + "\n"
    #expect(refusal(files) == "sprites.tiles line 128: expected 128 lines, found 127")
}

@Test func refusalShowsOnlyTheStartOfAVeryLongBadValue() {
    let marks = String(repeating: "\u{301}", count: 1000)
    let line = "8" + marks + String(repeating: "0", count: 127)
    let reason = "column 1: expected a color 0–7, found 8" + marks
    #expect(
        refusal(changing: "background.tiles", line: 1, to: line)
            == "background.tiles line 1: " + String(reason.unicodeScalars.prefix(200)) + "…")
}

@Test func malformedMapFilesAreRefusedNamingTheFileAndLine() {
    let emptyRow = String(repeating: "0000 ", count: 127) + "0000"
    var files = sampleCart().files
    files["back.map"] = lines(files["back.map"]).dropLast().joined(separator: "\n") + "\n"
    #expect(refusal(files) == "back.map: 31 rows; a layer is 32, 64 or 128 cells high")
    files["back.map"] = ""
    #expect(refusal(files) == "back.map: 0 rows; a layer is 32, 64 or 128 cells high")
    files["back.map"] = "0000\n"
    #expect(refusal(files) == "back.map: 1 row; a layer is 32, 64 or 128 cells high")

    files = sampleCart().files
    files["front.map"] = String(repeating: String(repeating: "0000 ", count: 47) + "0000\n", count: 64)
    #expect(refusal(files) == "front.map: 48 columns; a layer is 32, 64 or 128 cells wide")
    files["front.map"] = String(repeating: "0000\n", count: 32)
    #expect(refusal(files) == "front.map: 1 column; a layer is 32, 64 or 128 cells wide")

    #expect(
        refusal(changing: "back.map", line: 7, to: String(emptyRow.dropLast(5)))
            == "back.map line 7: expected 128 cells, found 127")
    let flipProblem = "expected two hex digits of tile, a palette 0–7 and a flip 0–3, found"
    for cell in ["0184", "0080", "000", "00000", "zz00"] {
        #expect(
            refusal(changing: "front.map", line: 2, to: "0000 0000 0000 0000 \(cell)" + String(repeating: " 0000", count: 59))
                == "front.map line 2: cell 5: \(flipProblem) \(cell)")
    }

    files = sampleCart().files
    files["window.map"] = String(repeating: String(repeating: "0000 ", count: 63) + "0000\n", count: 32)
    #expect(refusal(files) == "window.map: 64 by 32 cells; the window is 32 by 32")
}

@Test func loneCarriageReturnInFrontMapIsRefusedNamingItsLine() {
    var files = sampleCart().files
    var mapLines = lines(files["front.map"])
    mapLines[1] += "\r" + mapLines.remove(at: 2)
    files["front.map"] = mapLines.joined(separator: "\n") + "\n"
    #expect(refusal(files) == "front.map line 2: found \\r alone; lines end with \\n or \\r\\n")
}

@Test func loneCarriageReturnInASheetIsRefusedNamingTheLineHoldingIt() {
    var files = sampleCart().files
    var sheetLines = lines(files["background.tiles"])
    sheetLines[4] += "\r" + sheetLines.remove(at: 5)
    files["background.tiles"] = sheetLines.joined(separator: "\n") + "\n"
    #expect(refusal(files) == "background.tiles line 5: found \\r alone; lines end with \\n or \\r\\n")
}

@Test func byteOrderMarkAtTheStartOfEachCartFileIsIgnored() throws {
    let cart = sampleCart()
    #expect(try Cart(files: cart.files.mapValues { "\u{FEFF}" + $0 }) == cart)
}

@Test func secondByteOrderMarkIsNotIgnored() {
    var files = sampleCart().files
    files["front.map"] = "\u{FEFF}\u{FEFF}" + files["front.map"]!
    #expect(refusal(files)?.hasPrefix("front.map line 1: cell 1:") == true)
}

@Test func missingMapFileIsRefusedNamingTheFileItsFormatNeeds() {
    var files = sampleCart().files
    files["back.map"] = nil
    files["map.map"] = formatFourFiles(of: sampleCart())["map.map"]
    #expect(refusal(files) == "back.map: file is missing")

    files = formatFourFiles(of: sampleCart())
    files["map.map"] = nil
    #expect(refusal(files) == "map.map: file is missing")
}

@Test func badCartJSONIsRefused() {
    #expect(refusal(cartJSON: "{\"format\": 1, \"name\": ") == "cart.json: not valid JSON")
    #expect(
        refusal(cartJSON: "{\"format\": 7, \"name\": \"Room\"}")
            == "cart.json: This cart was made with a newer FES (format 7); this FES reads format 6.")
    #expect(
        refusal(cartJSON: "{\"format\": 7, \"title\": \"Room\"}")
            == "cart.json: This cart was made with a newer FES (format 7); this FES reads format 6.")
    #expect(refusal(cartJSON: "{\"format\": 1, \"name\": \" \\t \"}") == "cart.json: the name is empty")
    #expect(refusal(cartJSON: "{\"format\": 1, \"name\": \"\\u200b\\u200b\"}") == "cart.json: the name is empty")
}


@Test func nameLengthIsCountedInCharactersUpToSixtyFour() throws {
    let accentedE = "e\u{301}"
    var cart = sampleCart()
    cart.name = String(repeating: accentedE, count: 64)
    #expect(try Cart(files: cart.files).name == cart.name)
    cart.name += accentedE
    #expect(refusal(cart.files) == "cart.json: the name is longer than 64 characters")
    cart.name = String(repeating: "a", count: 700)
    #expect(refusal(cart.files) == "cart.json: the name is longer than 64 characters")
}

private let longestEmoji = "\u{1F469}\u{1F3FB}\u{200D}\u{2764}\u{FE0F}\u{200D}\u{1F48B}\u{200D}\u{1F468}\u{1F3FF}"

@Test func nameOfSixtyFourOfTheLongestEmojiIsAccepted() throws {
    var cart = sampleCart()
    cart.name = String(repeating: longestEmoji, count: 64)
    #expect(try Cart(files: cart.files).name == cart.name)
}

@Test func nameOfOneLetterWithHundredsOfAccentsIsRefused() {
    var cart = sampleCart()
    cart.name = "a" + String(repeating: "\u{301}", count: 640)
    #expect(refusal(cart.files) == "cart.json: name has too many accents or emoji")
}

@Test func copyOfALegalNameHasALegalName() {
    let accents = String(repeating: "\u{301}", count: 10)
    for name in [String(repeating: longestEmoji, count: 64), String(repeating: "a" + accents, count: 58)] {
        #expect(nameProblem(name) == nil)
        let copy = copyName(of: name)
        #expect(copy.hasSuffix(" copy"))
        #expect(nameProblem(copy) == nil)
    }
}

@Test func copyNameAppendsCopyToAShortName() {
    #expect(copyName(of: "Space Cats") == "Space Cats copy")
}

@Test func copyNameCutsALongNameToSixtyFourCharacters() {
    for length in [60, 64] {
        let copy = copyName(of: String(repeating: "a", count: length))
        #expect(copy == String(repeating: "a", count: 59) + " copy")
        #expect(nameProblem(copy) == nil)
    }
}

@Test func copyNameCountsCharactersNotScalars() {
    let accentedE = "e\u{301}"
    let waveWithSkinTone = "\u{1F44B}\u{1F3FD}"
    for character in [accentedE, waveWithSkinTone] {
        let copy = copyName(of: String(repeating: character, count: 64))
        #expect(copy == String(repeating: character, count: 59) + " copy")
        #expect(nameProblem(copy) == nil)
    }
}

@Test func nameWithALineBreakIsRefused() {
    #expect(
        refusal(cartJSON: "{\"format\": 1, \"name\": \"a\\nb\"}")
            == "cart.json: the name contains a line break or control character")
}

@Test func formatBelowOneIsRefused() {
    #expect(refusal(cartJSON: "{\"format\": 0, \"name\": \"Room\"}") == "cart.json: format 0 is not valid")
}

@Test func cartJSONIsReadInEitherKeyOrderWithAnyJSONWhitespace() throws {
    #expect(try parseCartJSON(" \r\n\t{\n\"name\"\t:\"Room\" ,\r\n \"format\":1 } \n") == (1, "Room"))
}

@Test func cartJSONNameEscapesAreDecoded() throws {
    let json = "{\"format\": 1, \"name\": \"\\u00e9\\u00C9\\ud83c\\udfae\\/\\\\\\\"\"}"
    #expect(try parseCartJSON(json).name == "éÉ🎮/\\\"")
}

@Test func cartJSONNameWithAControlCharacterIsWrittenEscaped() {
    let cart = Cart(name: "a\tb\u{1f}c", mainLua: "")
    #expect(cart.files["cart.json"] == "{\n  \"format\" : 6,\n  \"name\" : \"a\\tb\\u001fc\"\n}\n")
}

@Test func cartJSONNameEscapesQuotesBackslashesAndShortFormControlsButNotNonASCII() {
    let cart = Cart(name: "\u{8}\u{c}\"\\é🎮", mainLua: "")
    #expect(cart.files["cart.json"] == "{\n  \"format\" : 6,\n  \"name\" : \"\\b\\f\\\"\\\\é🎮\"\n}\n")
}

@Test func invalidStringsInCartJSONAreRefused() {
    for name in ["\\ud83c", "\\ud83cx", "\\udfae", "\\ud83c\\u0041", "\\x", "\\u12g4", "\\u+123", "a\tb"] {
        #expect(refusal(cartJSON: "{\"format\": 1, \"name\": \"\(name)\"}") == "cart.json: not valid JSON")
    }
}

@Test func duplicateKeysAndTrailingDataAreRefused() {
    #expect(
        refusal(cartJSON: "{\"format\": 1, \"name\": \"A\", \"name\": \"B\"}") == "cart.json: \"name\" appears twice")
    #expect(refusal(cartJSON: "{\"format\": 1, \"name\": \"A\"} x") == "cart.json: not valid JSON")
    #expect(refusal(cartJSON: "{\"format\": 1, \"name\": \"A\"}}") == "cart.json: not valid JSON")
    #expect(refusal(cartJSON: "{\"format\": 1, \"name\": \"A\",}") == "cart.json: not valid JSON")
    #expect(refusal(cartJSON: "[1]") == "cart.json: expected a JSON object")
}

@Test func formatThatIsNotAPlainIntegerIsRefused() {
    for format in ["1.0", "1e0", "\"1\"", "true", "99999999999999999999"] {
        #expect(
            refusal(cartJSON: "{\"format\": \(format), \"name\": \"Room\"}")
                == "cart.json: \"format\" must be an integer and \"name\" a string")
    }
    for format in ["01", "-", "1.", ".5", "1e", "+1"] {
        #expect(refusal(cartJSON: "{\"format\": \(format), \"name\": \"Room\"}") == "cart.json: not valid JSON")
    }
    #expect(refusal(cartJSON: "{\"format\": -1, \"name\": \"Room\"}") == "cart.json: format -1 is not valid")
}

@Test func unknownKeysWithNestedValuesAreIgnored() throws {
    let extra = "\"palette\": [[1, -2.5e-3], {\"a\": null, \"b\": false}, true, \"\\u0041\"]"
    #expect(try parseCartJSON("{\"format\": 1, \(extra), \"name\": \"Room\"}").name == "Room")
    #expect(
        refusal(cartJSON: "{\(extra), \"format\": 7}")
            == "cart.json: This cart was made with a newer FES (format 7); this FES reads format 6.")
}

@Test func deeplyNestedCartJSONIsRefusedWithoutCrashing() {
    let nested = String(repeating: "[", count: 100_000) + String(repeating: "]", count: 100_000)
    #expect(refusal(cartJSON: "{\"format\": 1, \"name\": \"Room\", \"x\": \(nested)}") == "cart.json: not valid JSON")
}

private func z64HexFromLospec() throws -> String {
    String(decoding: try fixture("z64.hex"), as: UTF8.self)
}

private func formatOneFiles(of cart: Cart) -> [String: String] {
    var files = formatFourFiles(of: cart)
    files["cart.json"] = files["cart.json"]!.replacing("\"format\" : 4", with: "\"format\" : 1")
    files["main-palette.hex"] = nil
    return files
}

@Test func defaultMainPaletteIsWrittenAsLospecsZ64() throws {
    let lospec = try z64HexFromLospec()
    #expect(Cart(name: "Demo", mainLua: "").files["main-palette.hex"] == lospec.replacing("\r\n", with: "\n"))
}

@Test func lospecsZ64DownloadLoadsAsTheDefaultMainPalette() throws {
    var files = Cart(name: "Demo", mainLua: "").files
    files["main-palette.hex"] = try z64HexFromLospec().uppercased()
    #expect(try Cart(files: files).mainPalette == MainPalette())
}

@Test func malformedMainPaletteIsRefusedNamingTheFileAndLine() {
    for color in ["#4d30bf", "4d30b", "4d30bg", "4d30bf "] {
        #expect(
            refusal(changing: "main-palette.hex", line: 5, to: color)
                == "main-palette.hex line 5: expected a color rrggbb, found \(color)")
    }
    var files = sampleCart().files
    files["main-palette.hex"] = lines(files["main-palette.hex"]).dropLast().joined(separator: "\n") + "\n"
    #expect(refusal(files) == "main-palette.hex line 64: expected 64 lines, found 63")
}

@Test func cartWithoutAMainPaletteIsRefused() {
    var files = sampleCart().files
    files["main-palette.hex"] = nil
    #expect(refusal(files) == "main-palette.hex: file is missing")
}

@Test func formatOneCartLoadsWithTheDefaultMainPaletteAndIsWrittenAsFormatSix() throws {
    var cart = sampleCart()
    cart.mainPalette = MainPalette()
    let loaded = try Cart(files: formatOneFiles(of: cart))
    #expect(loaded == cartLoadedFromFormatFourFiles(of: cart))
    #expect(loaded.files["cart.json"]!.contains("\"format\" : 6"))
}

@Test func formatFourCartLoadsItsMapAsTheBackLayerAndIsWrittenAsFormatSix() throws {
    let loaded = try Cart(files: formatFourFiles(of: sampleCart()))
    #expect(loaded == cartLoadedFromFormatFourFiles(of: sampleCart()))
    #expect(!loaded.fileNames.contains("map.map"))
    #expect(loaded.files["map.map"] == nil)
    #expect(loaded.files["cart.json"]!.contains("\"format\" : 6"))
}

@Test func formatOneCartIgnoresAMainPaletteFile() throws {
    var files = formatOneFiles(of: sampleCart())
    files["main-palette.hex"] = "not a palette"
    #expect(try Cart(files: files).mainPalette == MainPalette())
}

@Test func formatFiveCartLoadsSilentEvenWithSoundFilesAndIsWrittenAsFormatSix() throws {
    var files = formatFiveFiles(of: sampleCart())
    files["sounds.sfx"] = "left by a save that was cut off"
    let loaded = try Cart(files: files)
    #expect(loaded == cartLoadedFromFormatFiveFiles(of: sampleCart()))
    #expect(loaded.files["cart.json"]!.contains("\"format\" : 6"))
}

@Test(arguments: ["sounds.sfx", "waves.hex", "music.song"])
func formatSixCartWithoutASoundFileIsRefused(file: String) {
    var files = sampleCart().files
    files[file] = nil
    #expect(refusal(files) == "\(file): file is missing")
}

@Test(arguments: [
    ("sounds.sfx", "x", "expected 36 fields (kind, speed, loop start, loop end and 32 steps), found 1"),
    ("waves.hex", "0", "expected 32 hex digits, found 1"),
    ("music.song", "-- -- -- -- 8", "expected flags 0–7, found 8"),
])
func damagedSoundFileIsRefusedNamingItAndTheLine(file: String, line: String, reason: String) {
    #expect(refusal(changing: file, line: 3, to: line) == "\(file) line 3: \(reason)")
}
