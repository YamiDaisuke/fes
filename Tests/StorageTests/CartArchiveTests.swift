import Console
import Foundation
@testable import Storage
import Testing

private func refusal(_ archive: [UInt8]) -> String? {
    do {
        _ = try Cart(fesArchive: archive)
        return nil
    } catch {
        return "\(error)"
    }
}

private func archive(of cart: Cart, changing changes: [String: [UInt8]?] = [:]) -> [UInt8] {
    var entries = cart.files.mapValues { Array($0.utf8) }
    for (name, bytes) in changes {
        entries[name] = bytes
    }
    return storedZip(entries.sorted { $0.key < $1.key }.map { (name: $0.key, bytes: $0.value) })
}

@Test func cartSurvivesAFesArchiveRoundTrip() throws {
    var cart = sampleCart()
    cart.replaceText(ofCodeFile: "main.lua", with: "print(\"a\\0b\")\n-- \u{0}\n")
    cart.backgroundPalettes.setMainPaletteIndex(12, palette: 3, index: 1)

    #expect(try Cart(fesArchive: cart.fesArchive) == cart)
}

@Test func formatFiveArchiveMadeByInfoZipLoadsSilent() throws {
    // Made with: zip -0 -X -D format-5-made-by-zip.fes * in a folder holding T71's format 5 Cart(name: "Fixture", mainLua: "print(1)").files, with these three map cells.
    var expected = Cart(name: "Fixture", mainLua: "print(1)")
    expected.backMap[column: 3, row: 1] = Tilemap.Cell(tile: 26, palette: 3, isFlippedHorizontally: true)
    expected.frontMap[column: 0, row: 2] = Tilemap.Cell(tile: 1, palette: 1)
    expected.windowMap[column: 31, row: 31] = Tilemap.Cell(tile: 255, palette: 7)
    #expect(try Cart(fesArchive: fixture("format-5-made-by-zip.fes")) == expected)
}

@Test func formatFourArchiveMadeByInfoZipLoadsItsMapAsTheBackLayerAndIsWrittenWithoutMapMap() throws {
    // Made with: zip -0 -X -D format-4-made-by-zip.fes * in a folder holding T58's format 4 Cart(name: "Fixture", mainLua: "print(1)").files, with map cells (3, 1) = 1a3 and (31, 31) = ff7.
    let cart = try Cart(fesArchive: fixture("format-4-made-by-zip.fes"))
    var expected = Cart(name: "Fixture", mainLua: "print(1)")
    expected.backMap[column: 3, row: 1] = Tilemap.Cell(tile: 26, palette: 3)
    expected.backMap[column: 31, row: 31] = Tilemap.Cell(tile: 255, palette: 7)
    #expect(cart == expected)
    #expect(!cart.fileNames.contains("map.map"))
}

@Test func formatOneArchiveMadeByInfoZipLoadsWithTheDefaultMainPalette() throws {
    // Made with: zip -0 -X -D made-by-zip.fes * in a folder holding T15b's format 1 Cart(name: "Fixture", mainLua: "print(1)").files.
    let cart = try Cart(fesArchive: fixture("made-by-zip.fes"))
    #expect(cart == Cart(name: "Fixture", mainLua: "print(1)"))
    #expect(cart.mainPalette == MainPalette())
}

@Test func formatOneArchiveMadeByInfoZipWithExtraFieldsAndACommentLoadsWithTheDefaultMainPalette() throws {
    // Made with: echo "A cart for FES" | zip -0 -D -z made-by-zip-with-extras-and-a-comment.fes * in the same format 1 folder.
    let cart = try Cart(fesArchive: fixture("made-by-zip-with-extras-and-a-comment.fes"))
    #expect(cart == Cart(name: "Fixture", mainLua: "print(1)"))
    #expect(cart.mainPalette == MainPalette())
}

@Test func unknownEntriesAreIgnored() throws {
    let cart = Cart(name: "Demo", mainLua: "print(1)")
    let withExtras = archive(of: cart, changing: ["__MACOSX/._cart.json": [0, 0xFF], "notes.txt": Array("hi".utf8)])

    #expect(try Cart(fesArchive: withExtras) == cart)
}

@Test func entryNamedLikeACartFileInAnotherCaseAsAFolderOrWithALeadingPathIsRefused() {
    let cart = Cart(name: "Demo", mainLua: "print(1)")

    #expect(refusal(archive(of: cart, changing: ["MAIN.LUA": Array("print(2)".utf8)])) == "MAIN.LUA could be unzipped as main.lua")
    #expect(refusal(archive(of: cart, changing: ["main.lua/": []])) == "main.lua/ could be unzipped as main.lua")
    #expect(refusal(archive(of: cart, changing: ["./main.lua": Array("print(2)".utf8)])) == "./main.lua could be unzipped as main.lua")
    #expect(refusal(archive(of: cart, changing: ["/Map.map": []])) == "/Map.map could be unzipped as map.map")
}

@Test func otherCodeFilesLoadSortedAfterMainLuaWhateverTheArchiveOrder() throws {
    let files = threeFileCart().files
    let reversed = storedZip(files.keys.sorted(by: >).map { (name: $0, bytes: Array(files[$0]!.utf8)) })
    #expect(try Cart(fesArchive: reversed).codeFiles.map(\.name) == ["main.lua", "enemy_2.lua", "player.lua"])
}

@Test func codeFileEntryInAFolderOrAnotherCaseIsRefusedNamingIt() {
    let cart = Cart(name: "Demo", mainLua: "print(1)")

    #expect(
        refusal(archive(of: cart, changing: ["src/player.lua": []]))
            == "src/player.lua: code file names use a–z, 0–9 and _, such as player.lua")
    #expect(refusal(archive(of: cart, changing: ["Player.lua": []])) == "Player.lua could be unzipped as player.lua")
    #expect(refusal(archive(of: cart, changing: ["./enemy.lua": []])) == "./enemy.lua could be unzipped as enemy.lua")
}

@Test func archiveWithoutMainLuaNamesTheMissingFile() {
    #expect(refusal(archive(of: Cart(name: "Demo", mainLua: ""), changing: ["main.lua": nil])) == "main.lua: file is missing")
}

@Test func cartFileThatIsNotUTF8IsRefused() {
    var map = Array(Cart(name: "Demo", mainLua: "").files["back.map"]!.utf8)
    map[0] = 0xFF

    #expect(refusal(archive(of: Cart(name: "Demo", mainLua: ""), changing: ["back.map": map])) == "back.map: not valid UTF-8")
}

@Test func byteOrderMarkAtTheStartOfEachCartFileInAFesArchiveIsIgnored() throws {
    let cart = sampleCart()
    let filesWithByteOrderMarks = cart.files.mapValues { [0xEF, 0xBB, 0xBF] + Array($0.utf8) as [UInt8]? }

    #expect(try Cart(fesArchive: archive(of: cart, changing: filesWithByteOrderMarks)) == cart)
}

@Test func fileLargerThan8MiBIsRefusedBeforeItIsRead() {
    #expect(refusal([UInt8](repeating: 0, count: Cart.largestArchiveBytes + 1)) == "larger than 8 MiB")
}

@Test func fesFileNameReplacesCharactersFilesRejectsAndAvoidsHiddenFiles() {
    #expect(fesFileName(forCartName: "a/b:c") == "a-b-c.fes")
    #expect(fesFileName(forCartName: " .hidden ") == "-hidden.fes")
    #expect(fesFileName(forCartName: "Demo") == "Demo.fes")
}

@Test func fesFileNameKeepsWholeCharactersWithin200Bytes() {
    let family = "👨‍👩‍👧‍👦"
    #expect(fesFileName(forCartName: String(repeating: family, count: 64)) == String(repeating: family, count: 8) + ".fes")
}

@Test func fesFileNameIsNeverHiddenWhenTheCutLeavesOnlySpacesOrNothing() {
    #expect(fesFileName(forCartName: String(repeating: "\u{3000}", count: 63) + "👨‍👩‍👧‍👦") == "👨‍👩‍👧‍👦.fes")
    #expect(fesFileName(forCartName: "e" + String(repeating: "\u{301}", count: 100)) == "cart.fes")
}

@Test func fesFileNameReplacesRejectedCharactersAndLeadingDotsEvenWhenAMarkFollowsThem() {
    #expect(fesFileName(forCartName: ".\u{301}abc") == "-\u{301}abc.fes")
    #expect(fesFileName(forCartName: "a/\u{301}b:\u{200D}c|\u{FE0F}") == "a-\u{301}b-\u{200D}c-\u{FE0F}.fes")
}
