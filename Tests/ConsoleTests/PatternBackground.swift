import Console

func ppuWithPatternBackground(columns: Int = 32) -> PPU {
    let patternTiles = 8
    var ppu = PPU()
    ppu.background = Tilemap(columns: columns, rows: 32)!
    for tile in 0..<patternTiles {
        for y in 0..<8 {
            for x in 0..<8 {
                let isGridLine = x == 0 || y == 0
                let color = isGridLine ? 0 : (x < y ? tile : 7 - tile)
                ppu.backgroundTiles.setPixel(tile: tile, x: x, y: y, color: color)
            }
        }
    }
    for row in 0..<ppu.background.rows {
        for column in 0..<columns {
            ppu.background[column: column, row: row] = Tilemap.Cell(tile: column * patternTiles / columns, palette: row / 4)
        }
    }
    return ppu
}
