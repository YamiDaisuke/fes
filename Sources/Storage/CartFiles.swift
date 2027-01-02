private let formatVersion = 6
private let firstFormatWithMainPalette = 2
private let firstFormatWithLayers = 5
private let firstFormatWithSounds = 6
private let longestName = 64
// WebKit's layout time grows with the square of a run of combining marks: docs/decisions/082-how-much-text-a-cart-name-holds.md.
private let mostNameCodePoints = 640

extension Cart {
    public static let fixedFileNames = ["cart.json", "main.lua", "background.tiles", "sprites.tiles", "main-palette.hex", "palettes.pal", "back.map", "front.map", "window.map", "sounds.sfx", "waves.hex", "music.song", "label.hex"]
    public static let olderFormatFileNames = ["map.map"]
    public static let fixedFileNamesRead = fixedFileNames + olderFormatFileNames

    public init(files: [String: String]) throws(CartFileError) {
        let cartJSON = try parseCartJSON(fileText("cart.json", in: files))
        self.init(name: cartJSON.name, mainLua: withLFLineEndings(try fileText("main.lua", in: files)))
        if cartJSON.format >= firstFormatWithMainPalette {
            mainPalette = try parseMainPalette(fileText("main-palette.hex", in: files), file: "main-palette.hex")
        }
        backgroundTiles = try parseTileSheet(fileText("background.tiles", in: files), file: "background.tiles")
        spriteTiles = try parseTileSheet(fileText("sprites.tiles", in: files), file: "sprites.tiles")
        (backgroundPalettes, spritePalettes) = try parsePalettes(fileText("palettes.pal", in: files), file: "palettes.pal")
        if cartJSON.format >= firstFormatWithLayers {
            backMap = try parseMap(fileText("back.map", in: files), file: "back.map")
            frontMap = try parseMap(fileText("front.map", in: files), file: "front.map")
            windowMap = try parseMap(fileText("window.map", in: files), file: "window.map")
            guard windowMap.columns == 32, windowMap.rows == 32 else {
                throw CartFileError(
                    file: "window.map", reason: "\(windowMap.columns) by \(windowMap.rows) cells; the window is 32 by 32")
            }
        } else {
            backMap = try parseOlderFormatMap(fileText("map.map", in: files), file: "map.map")
        }
        if cartJSON.format >= firstFormatWithSounds {
            soundEffects = try parseSoundEffects(fileText("sounds.sfx", in: files), file: "sounds.sfx")
            waveShapes = try parseWaveShapes(fileText("waves.hex", in: files), file: "waves.hex")
            musicPatterns = try parseMusicPatterns(
                fileText("music.song", in: files), file: "music.song", soundEffects: soundEffects)
        }
        if let text = files["label.hex"] {
            label = try parseLabel(withoutByteOrderMark(text), file: "label.hex")
        }
        for name in files.keys.sorted() where name != "main.lua" && endsInLua(name) {
            if let problem = codeFileNameProblem(name) {
                throw CartFileError(file: shownEntryName(name), reason: problem)
            }
            guard codeFiles.count < Cart.largestCodeFileCount else {
                throw CartFileError(file: name, reason: tooManyCodeFiles)
            }
            codeFiles.append(CodeFile(name: name, text: withLFLineEndings(try fileText(name, in: files))))
        }
    }

    public var fileNames: [String] {
        var names = Cart.fixedFileNames
        if label == nil {
            names.removeAll { $0 == "label.hex" }
        }
        return names + codeFiles.dropFirst().map(\.name)
    }

    public var files: [String: String] {
        var files = [
            "cart.json": cartJSONText(name: name),
            "background.tiles": tileSheetText(backgroundTiles),
            "sprites.tiles": tileSheetText(spriteTiles),
            "main-palette.hex": mainPaletteText(mainPalette),
            "palettes.pal": paletteText(background: backgroundPalettes, sprites: spritePalettes),
            "back.map": mapText(backMap),
            "front.map": mapText(frontMap),
            "window.map": mapText(windowMap),
            "sounds.sfx": soundEffectsText(soundEffects),
            "waves.hex": waveShapesText(waveShapes),
            "music.song": musicPatternsText(musicPatterns),
        ]
        if let label {
            files["label.hex"] = labelText(label)
        }
        for file in codeFiles {
            files[file.name] = file.text
        }
        return files
    }
}

private func fileText(_ file: String, in files: [String: String]) throws(CartFileError) -> String {
    guard let text = files[file] else {
        throw CartFileError(file: file, reason: "file is missing")
    }
    return withoutByteOrderMark(text)
}

private func withLFLineEndings(_ text: String) -> String {
    String(text.map { $0 == "\r\n" || $0 == "\r" ? "\n" : $0 })
}

private func cartJSONText(name: String) -> String {
    "{\n  \"format\" : \(formatVersion),\n  \"name\" : \(jsonString(name))\n}\n"
}

public func parseCartJSON(_ text: String) throws(CartFileError) -> (format: Int, name: String) {
    let fields: [String: JSONValue]
    do {
        fields = try parseJSONObject(text)
    } catch {
        throw CartFileError(file: "cart.json", reason: error.reason)
    }
    let wrongTypes = CartFileError(file: "cart.json", reason: "\"format\" must be an integer and \"name\" a string")
    guard let formatValue = fields["format"] else {
        throw CartFileError(file: "cart.json", reason: "missing \"format\"")
    }
    guard case .number(let formatText) = formatValue, let format = Int(formatText) else {
        throw wrongTypes
    }
    guard format >= 1 else {
        throw CartFileError(file: "cart.json", reason: "format \(format) is not valid")
    }
    guard format <= formatVersion else {
        throw CartFileError(
            file: "cart.json",
            reason: "This cart was made with a newer FES (format \(format)); this FES reads format \(formatVersion).")
    }
    guard let nameValue = fields["name"] else {
        throw CartFileError(file: "cart.json", reason: "missing \"name\"")
    }
    guard case .string(let name) = nameValue else {
        throw wrongTypes
    }
    if let problem = nameProblem(name) {
        throw CartFileError(file: "cart.json", reason: problem)
    }
    return (format, name)
}

public func nameProblem(_ name: String) -> String? {
    if name.unicodeScalars.allSatisfy({ $0.properties.isWhitespace || $0.properties.generalCategory == .format }) {
        return "the name is empty"
    }
    if name.unicodeScalars.count > mostNameCodePoints {
        return "the name has more than \(mostNameCodePoints) Unicode code points"
    }
    if name.count > longestName {
        return "the name is longer than \(longestName) characters"
    }
    if name.contains(where: \.isNewline) || name.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) {
        return "the name contains a line break or control character"
    }
    return nil
}

public func copyName(of name: String) -> String {
    var start = name.prefix(longestName - " copy".count)
    while start.unicodeScalars.count > mostNameCodePoints - " copy".count {
        start.removeLast()
    }
    return start + " copy"
}
