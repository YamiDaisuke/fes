import Console
import Storage

func sampleCart() -> Cart {
    var cart = Cart(name: "Ünï \"quoted\" cart 🎮", mainLua: "print(\"héllo\")\nx = 1\n")
    cart.backgroundTiles.setPixel(tile: 255, x: 7, y: 7, color: 7)
    cart.spriteTiles.setPixel(tile: 255, x: 7, y: 7, color: 3)
    cart.spritePalettes.setMainPaletteIndex(63, palette: 7, index: 7)
    cart.mainPalette[63] = Color(rgb: 0x0a0b0c)
    cart.mainPalette[0] = Color(rgb: 0xabcdef)
    cart.backMap = Tilemap(columns: 128, rows: 32)!
    cart.backMap[column: 127, row: 31] = Tilemap.Cell(tile: 255, palette: 7)
    cart.frontMap = Tilemap(columns: 64, rows: 64)!
    cart.frontMap[column: 0, row: 0] = Tilemap.Cell(tile: 1, palette: 1)
    cart.frontMap[column: 63, row: 1] = Tilemap.Cell(tile: 2, palette: 2, isFlippedHorizontally: true)
    cart.frontMap[column: 2, row: 63] = Tilemap.Cell(tile: 3, palette: 3, isFlippedVertically: true)
    cart.frontMap[column: 3, row: 3] = Tilemap.Cell(
        tile: 4, palette: 4, isFlippedHorizontally: true, isFlippedVertically: true)
    cart.windowMap[column: 31, row: 0] = Tilemap.Cell(tile: 0x9c, palette: 6)
    cart.soundEffects = sampleSoundEffects()
    cart.waveShapes = sampleWaveShapes()
    cart.musicPatterns = sampleMusicPatterns()
    return cart
}

func sampleSoundEffects() -> [SoundEffect] {
    var soundEffects = APU().soundEffects
    for effect in SoundEffect.Effect.allCases {
        soundEffects[0].steps[Int(effect.rawValue)] = SoundEffect.Step(
            note: 26, tone: 3, volume: 12, effect: effect, parameter: 0x47)
    }
    soundEffects[1].kind = .wave
    soundEffects[1].ticksPerStep = 255
    soundEffects[1].loopStart = 31
    soundEffects[1].loopEnd = 32
    soundEffects[1].steps[0] = SoundEffect.Step(note: 95, tone: 7, volume: 15, effect: .slide, parameter: 255)
    soundEffects[2].loopStart = 31
    soundEffects[2].loopEnd = 5
    soundEffects[63].kind = .noise
    soundEffects[63].steps[31] = SoundEffect.Step(note: 1, tone: 1, volume: 1)
    return soundEffects
}

func sampleWaveShapes() -> [WaveShape] {
    var shapes = WaveShape.defaults
    shapes[7] = WaveShape(heights: (0..<32).map { UInt8($0 / 2) })
    return shapes
}

func sampleMusicPatterns() -> [MusicPattern] {
    var patterns = APU().musicPatterns
    for flags in 0..<8 {
        patterns[flags].startsLoop = flags & 1 != 0
        patterns[flags].loopsBack = flags & 2 != 0
        patterns[flags].stops = flags & 4 != 0
    }
    patterns[63].soundEffectNumbers = [0, 2, 1, 63]
    return patterns
}

func threeFileCart() -> Cart {
    let otherCodeFiles = ["player.lua": "return {x = 1}\n", "enemy_2.lua": "-- 🎮 \"q\" \\\n\treturn true\n"]
    return try! Cart(files: sampleCart().files.merging(otherCodeFiles) { $1 })
}

func formatFiveFiles(of cart: Cart) -> [String: String] {
    var files = cart.files
    files["cart.json"] = files["cart.json"]!.replacing("\"format\" : 6", with: "\"format\" : 5")
    files["sounds.sfx"] = nil
    files["waves.hex"] = nil
    files["music.song"] = nil
    return files
}

func cartLoadedFromFormatFiveFiles(of cart: Cart) -> Cart {
    let silent = Cart(name: "", mainLua: "")
    var loaded = cart
    loaded.soundEffects = silent.soundEffects
    loaded.waveShapes = silent.waveShapes
    loaded.musicPatterns = silent.musicPatterns
    return loaded
}

func formatFourFiles(of cart: Cart) -> [String: String] {
    var files = formatFiveFiles(of: cart)
    files["cart.json"] = files["cart.json"]!.replacing("\"format\" : 5", with: "\"format\" : 4")
    files["back.map"] = nil
    files["front.map"] = nil
    files["window.map"] = nil
    let emptyRow = Array(repeating: "000", count: 32).joined(separator: " ")
    let lastRow = Array(repeating: "000", count: 31).joined(separator: " ") + " ff7"
    files["map.map"] = Array(repeating: emptyRow + "\n", count: 31).joined() + lastRow + "\n"
    return files
}

func cartLoadedFromFormatFourFiles(of cart: Cart) -> Cart {
    var loaded = cartLoadedFromFormatFiveFiles(of: cart)
    loaded.backMap = Tilemap()
    loaded.backMap[column: 31, row: 31] = Tilemap.Cell(tile: 255, palette: 7)
    loaded.frontMap = Tilemap()
    loaded.windowMap = Tilemap()
    return loaded
}
