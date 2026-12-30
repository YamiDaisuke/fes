import Console

public struct Cart: Equatable {
    public var name: String
    public internal(set) var codeFiles: [CodeFile]
    public var mainPalette = MainPalette()
    public var backgroundTiles = TileBank()
    public var spriteTiles = TileBank()
    public var backgroundPalettes = PaletteBank()
    public var spritePalettes = PaletteBank()
    public var backMap = Tilemap()
    public var frontMap = Tilemap()
    public var windowMap = Tilemap()
    public var soundEffects = [SoundEffect](repeating: SoundEffect(), count: APU.soundEffectCount)
    public var waveShapes = WaveShape.defaults
    public var musicPatterns = [MusicPattern](repeating: MusicPattern(), count: APU.musicPatternCount)
    public var label: CartLabel?

    public init(name: String, mainLua: String) {
        self.name = name
        codeFiles = [CodeFile(name: "main.lua", text: mainLua)]
    }
}
