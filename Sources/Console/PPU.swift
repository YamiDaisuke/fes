public struct PPU {
    public var mainPalette = MainPalette()
    public var backgroundTiles = TileBank()
    public var backgroundPalettes = PaletteBank()
    public var spriteTiles = TileBank()
    public var spritePalettes = PaletteBank()
    public var back = Tilemap()
    public var front = Tilemap()
    public var window = Tilemap()
    public var sprites = SpriteTable()
    public var backScrollX = 0
    public var backScrollY = 0
    public var frontScrollX = 0
    public var frontScrollY = 0
    public var windowX = 0
    public var windowY = 0

    public init() {}

    public func render(into framebuffer: inout Framebuffer) {
        var layerIndices = [Int](repeating: 0, count: Screen.width)
        for y in 0..<Screen.height {
            drawLayer(
                back, scrollX: backScrollX, scrollY: backScrollY, emptyIsSeeThrough: false,
                scanline: y, layerIndices: &layerIndices, into: &framebuffer
            )
            drawLayer(
                front, scrollX: frontScrollX, scrollY: frontScrollY, emptyIsSeeThrough: true,
                scanline: y, layerIndices: &layerIndices, into: &framebuffer
            )
            drawSprites(scanline: y, over: layerIndices, into: &framebuffer)
            drawWindow(scanline: y, into: &framebuffer)
        }
    }

    private func drawLayer(
        _ map: Tilemap, scrollX: Int, scrollY: Int, emptyIsSeeThrough: Bool,
        scanline y: Int, layerIndices: inout [Int], into framebuffer: inout Framebuffer
    ) {
        for x in 0..<Screen.width {
            guard let shown = map.shownPixel(
                atX: x &+ scrollX, y: y &+ scrollY, tiles: backgroundTiles, emptyIsSeeThrough: emptyIsSeeThrough
            ) else { continue }
            framebuffer.setPixel(x: x, y: y, to: backgroundColor(palette: shown.palette, index: shown.colorIndex))
            layerIndices[x] = shown.colorIndex
        }
    }

    private func drawWindow(scanline y: Int, into framebuffer: inout Framebuffer) {
        let size = TileBank.tileSize
        let width = window.columns * size
        let height = window.rows * size
        let left = min(max(windowX, -width), Screen.width)
        let top = min(max(windowY, -height), Screen.height)
        let windowRow = y - top
        guard windowRow >= 0 && windowRow < height else { return }
        for x in max(left, 0)..<min(left + width, Screen.width) {
            guard let shown = window.shownPixel(
                atX: x - left, y: windowRow, tiles: backgroundTiles, emptyIsSeeThrough: true
            ) else { continue }
            framebuffer.setPixel(x: x, y: y, to: backgroundColor(palette: shown.palette, index: shown.colorIndex))
        }
    }

    private func backgroundColor(palette: Int, index: Int) -> Color {
        mainPalette[backgroundPalettes.mainPaletteIndex(palette: palette, index: index)]
    }

    private func drawSprites(scanline y: Int, over layerIndices: [Int], into framebuffer: inout Framebuffer) {
        let onScanline = sprites.sprites(onScanline: y)
        for sprite in onScanline.reversed() where sprite.isBehindBackground {
            drawSprite(sprite, scanline: y, over: layerIndices, into: &framebuffer)
        }
        for sprite in onScanline.reversed() where !sprite.isBehindBackground {
            drawSprite(sprite, scanline: y, over: layerIndices, into: &framebuffer)
        }
    }

    private func drawSprite(_ sprite: Sprite, scanline y: Int, over layerIndices: [Int], into framebuffer: inout Framebuffer) {
        let lastPixel = TileBank.tileSize - 1
        let rowFromTop = y - sprite.y
        let row = sprite.isFlippedVertically ? lastPixel - rowFromTop : rowFromTop
        for column in 0...lastPixel {
            let x = sprite.x + column
            if x < 0 || x >= Screen.width { continue }
            if sprite.isBehindBackground && layerIndices[x] != 0 { continue }
            let tileX = sprite.isFlippedHorizontally ? lastPixel - column : column
            let index = spriteTiles.colorIndex(tile: sprite.tile, x: tileX, y: row)
            if index == 0 { continue }
            framebuffer.setPixel(x: x, y: y, to: mainPalette[spritePalettes.mainPaletteIndex(palette: sprite.palette, index: index)])
        }
    }
}
