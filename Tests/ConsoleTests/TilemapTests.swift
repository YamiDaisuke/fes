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

@Test func growingKeepsEveryCellAtItsColumnAndRowAndFillsTheRestWithTileZero() {
    var map = Tilemap()
    let corner = Tilemap.Cell(tile: 9, palette: 5, isFlippedHorizontally: true)
    let origin = Tilemap.Cell(tile: 3, palette: 2, isFlippedVertically: true)
    map[column: 31, row: 31] = corner
    map[column: 0, row: 0] = origin
    let grown = map.resized(columns: 64, rows: 128)!
    #expect(grown.columns == 64 && grown.rows == 128)
    #expect(grown[column: 31, row: 31] == corner)
    #expect(grown[column: 0, row: 0] == origin)
    for (column, row) in [(32, 0), (0, 32), (63, 127)] {
        #expect(grown[column: column, row: row] == Tilemap.Cell(tile: 0, palette: 0))
    }
}

@Test func shrinkingCutsTheRightColumnsAndBottomRows() {
    var map = Tilemap(columns: 128, rows: 64)!
    let kept = Tilemap.Cell(tile: 7, palette: 6, isFlippedHorizontally: true, isFlippedVertically: true)
    map[column: 31, row: 31] = kept
    map[column: 40, row: 10] = Tilemap.Cell(tile: 1, palette: 1, isFlippedHorizontally: true)
    map[column: 10, row: 40] = Tilemap.Cell(tile: 2, palette: 3, isFlippedVertically: true)
    let shrunk = map.resized(columns: 32, rows: 32)!
    #expect(shrunk.columns == 32 && shrunk.rows == 32)
    #expect(shrunk[column: 31, row: 31] == kept)
    #expect(shrunk[column: 8, row: 10] == Tilemap.Cell(tile: 0, palette: 0))
    #expect(shrunk[column: 10, row: 8] == Tilemap.Cell(tile: 0, palette: 0))
}
