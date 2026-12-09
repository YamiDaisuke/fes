import Console
import Editors
import Testing

private var wideView: MapAreaLayout { MapAreaLayout(zoom: 2, fittingWidth: 698, height: 660) }
private var brush: Tilemap.Cell { Tilemap.Cell(tile: 9, palette: 5) }

private func pencil(from start: MapCell, to end: MapCell, on map: inout Tilemap, shownIn layout: MapAreaLayout = wideView) {
    var selection = MapSelection()
    selection.brush = brush
    selection.apply(.pencil, from: start, to: end, on: &map, shownIn: layout)
}

private func paintedColumns(ofRow row: Int, in map: Tilemap) -> [Int] {
    (0..<map.columns).filter { map[column: $0, row: row] == brush }
}

@Test func aStrokeAcrossTheLayersRightEdgePaintsOnlyInside() {
    var map = Tilemap()
    pencil(from: MapCell(column: 28, row: 5), to: MapCell(column: 36, row: 5), on: &map)
    #expect(paintedColumns(ofRow: 5, in: map) == [28, 29, 30, 31])
}

@Test func aFastStrokePaintsAConnectedLine() {
    var map = Tilemap()
    pencil(from: MapCell(column: 0, row: 0), to: MapCell(column: 5, row: 3), on: &map)
    let paintedRowOfColumn = (0...5).map { column in (0..<map.rows).filter { map[column: column, row: $0] == brush } }
    #expect(paintedRowOfColumn.allSatisfy { $0.count == 1 })
    let rows = paintedRowOfColumn.map { $0[0] }
    #expect(rows.first == 0 && rows.last == 3)
    #expect(zip(rows, rows.dropFirst()).allSatisfy { abs($0 - $1) <= 1 })
}

@Test func aStrokeStopsAtTheViewsEdge() {
    var map = Tilemap()
    let fiveByFourCells = MapAreaLayout(zoom: 2, fittingWidth: 86, height: 69)
    pencil(from: MapCell(column: 3, row: 1), to: MapCell(column: 8, row: 1), on: &map, shownIn: fiveByFourCells)
    #expect(paintedColumns(ofRow: 1, in: map) == [3, 4])
}

@Test func aStrokeOnAScrolledViewPaintsOnlyTheShownColumns() {
    var map = Tilemap(columns: 64, rows: 32)!
    var selection = MapSelection()
    selection.brush = brush
    selection.origin = MapCell(column: 20, row: 0)
    let fiveByFourCells = MapAreaLayout(zoom: 2, fittingWidth: 86, height: 69)
    selection.apply(.pencil, from: MapCell(column: 18, row: 1), to: MapCell(column: 26, row: 1), on: &map, shownIn: fiveByFourCells)
    #expect(paintedColumns(ofRow: 1, in: map) == [20, 21, 22, 23, 24])
}

@Test func thePencilPaintsPaletteAndFlips() {
    var map = Tilemap()
    var selection = MapSelection()
    selection.brush = Tilemap.Cell(tile: 9, palette: 5, isFlippedHorizontally: true, isFlippedVertically: false)
    selection.apply(.pencil, from: MapCell(column: 2, row: 2), to: MapCell(column: 2, row: 2), on: &map, shownIn: wideView)
    #expect(map[column: 2, row: 2] == selection.brush)
}

@Test func pickingACellCopiesItsTilePaletteAndFlipsIntoTheBrush() {
    var map = Tilemap()
    let cell = Tilemap.Cell(tile: 7, palette: 6, isFlippedHorizontally: false, isFlippedVertically: true)
    map[column: 4, row: 3] = cell
    var selection = MapSelection()
    selection.apply(.picker, from: MapCell(column: 4, row: 3), to: MapCell(column: 4, row: 3), on: &map, shownIn: wideView)
    #expect(selection.brush == cell)
}

@Test func pickingInTheVoidLeavesTheBrush() {
    var map = Tilemap()
    map[column: 8, row: 0] = Tilemap.Cell(tile: 7, palette: 6)
    var selection = MapSelection()
    selection.brush = brush
    selection.apply(.picker, from: MapCell(column: 40, row: 0), to: MapCell(column: 40, row: 0), on: &map, shownIn: wideView)
    #expect(selection.brush == brush)
}

@Test func theEraserLeavesAnEmptyCellWithoutPaletteOrFlips() {
    var map = Tilemap()
    map[column: 2, row: 2] = Tilemap.Cell(tile: 9, palette: 5, isFlippedHorizontally: true, isFlippedVertically: true)
    var selection = MapSelection()
    selection.apply(.eraser, from: MapCell(column: 2, row: 2), to: MapCell(column: 2, row: 2), on: &map, shownIn: wideView)
    #expect(map[column: 2, row: 2] == Tilemap.Cell(tile: 0, palette: 0))
}
