import Console
import Testing

@Test func cellCoordinatesWrapAtThirtyTwo() {
    var map = Tilemap()
    map[column: -1, row: 32] = Tilemap.Cell(tile: 9, palette: 2)
    #expect(map[column: 31, row: 0] == Tilemap.Cell(tile: 9, palette: 2))
    #expect(map[column: 63, row: -32] == Tilemap.Cell(tile: 9, palette: 2))
    #expect(map[column: 30, row: 0] == Tilemap.Cell(tile: 0, palette: 0))
    map[column: -1, row: -1] = Tilemap.Cell(tile: 4, palette: 1)
    #expect(map[column: 31, row: 31] == Tilemap.Cell(tile: 4, palette: 1))
}

@Test func cellTileAndPaletteWrapToTheirBitWidths() {
    var map = Tilemap()
    map[column: 0, row: 0] = Tilemap.Cell(tile: 257, palette: 9)
    #expect(map[column: 0, row: 0] == Tilemap.Cell(tile: 1, palette: 1))
    map[column: 0, row: 0] = Tilemap.Cell(tile: -1, palette: -1)
    #expect(map[column: 0, row: 0] == Tilemap.Cell(tile: 255, palette: 7))
}

@Test func wideMapWrapsColumnSixtyFourAndRowThirtyTwoToZero() {
    var map = Tilemap(columns: 64, rows: 32)!
    map[column: 64, row: 32] = Tilemap.Cell(tile: 5, palette: 3)
    #expect(map[column: 0, row: 0] == Tilemap.Cell(tile: 5, palette: 3))
    #expect(map[column: 32, row: 0] == Tilemap.Cell(tile: 0, palette: 0))
}

@Test func sizesOutsideThirtyTwoSixtyFourAndOneTwentyEightAreRefused() {
    for side in [16, 48, 256, 0, -32] {
        #expect(Tilemap(columns: side, rows: 32) == nil)
        #expect(Tilemap(columns: 32, rows: side) == nil)
    }
    #expect(Tilemap(columns: 128, rows: 32) != nil)
}

@Test func cellFlipsSurviveTheTileAndPaletteMask() {
    var map = Tilemap()
    map[column: 0, row: 0] = Tilemap.Cell(tile: 257, palette: 9, isFlippedHorizontally: true)
    #expect(map[column: 0, row: 0] == Tilemap.Cell(tile: 1, palette: 1, isFlippedHorizontally: true))
    map[column: 0, row: 0] = Tilemap.Cell(tile: 257, palette: 9, isFlippedVertically: true)
    #expect(map[column: 0, row: 0] == Tilemap.Cell(tile: 1, palette: 1, isFlippedVertically: true))
}
