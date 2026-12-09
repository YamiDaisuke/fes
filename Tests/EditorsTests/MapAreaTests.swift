import Console
import Editors
import GoldenImage
import Storage
import Testing

@Test func mapAreaFitsTheMostWholeCellsAtEachZoom() {
    let fourByTwo = MapAreaLayout(zoom: 2, fittingWidth: 69, height: 35)
    #expect(fourByTwo.columns == 4 && fourByTwo.rows == 2)
    #expect(fourByTwo.width == 69 && fourByTwo.height == 35)
    let onePixelShort = MapAreaLayout(zoom: 2, fittingWidth: 68, height: 34)
    #expect(onePixelShort.columns == 3 && onePixelShort.rows == 1)
    #expect(MapAreaLayout(zoom: 3, fittingWidth: 101, height: 0).columns == 4)
    #expect(MapAreaLayout(zoom: 4, fittingWidth: 133, height: 0).columns == 4)
    let ipadLandscape = MapAreaLayout(zoom: 2, fittingWidth: 498, height: 660)
    #expect(ipadLandscape.columns == 29 && ipadLandscape.rows == 38)
}

private func cartWithPalettesAndFlips(in layer: WritableKeyPath<Cart, Tilemap>) -> Cart {
    let palettesAndFlips = [
        [Tilemap.Cell(tile: 17, palette: 0),
         Tilemap.Cell(tile: 17, palette: 2, isFlippedHorizontally: true),
         Tilemap.Cell(tile: 17, palette: 2, isFlippedVertically: true),
         Tilemap.Cell(tile: 17, palette: 2, isFlippedHorizontally: true, isFlippedVertically: true)],
        [Tilemap.Cell(tile: 0, palette: 1),
         Tilemap.Cell(tile: 18, palette: 3)],
    ]
    var cart = cartWithPatternTiles()
    var map = Tilemap()
    for (row, cells) in palettesAndFlips.enumerated() {
        for (column, cell) in cells.enumerated() {
            map[column: column, row: row] = cell
        }
    }
    cart[keyPath: layer] = map
    return cart
}

private func expectMapArea(_ image: RGBAImage, matchesGolden name: String) throws {
    try expectImageMatchesGolden(rgba: image.rgba, width: image.width, height: image.height, named: name)
}

@Test func backLayerDrawsEveryTileAndColorInItsPaletteAndFlips() throws {
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 69, height: 35)
    let image = mapAreaImage(of: cartWithPalettesAndFlips(in: \.backMap), selection: MapSelection(), cursor: nil, layout: layout)
    try expectMapArea(image, matchesGolden: "map-back-palettes-and-flips-zoom-2")
}

@Test func frontLayerDrawsTileZeroAndColorZeroAsChecker() throws {
    var selection = MapSelection()
    selection.layer = .front
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 69, height: 35)
    let image = mapAreaImage(of: cartWithPalettesAndFlips(in: \.frontMap), selection: selection, cursor: nil, layout: layout)
    try expectMapArea(image, matchesGolden: "map-front-empty-and-color-zero-as-checker")
}

@Test func cellsPastTheMapsRightAndBottomEdgesAreVoid() throws {
    var cart = cartWithPatternTiles()
    for row in 0..<32 {
        for column in 0..<32 {
            cart.backMap[column: column, row: row] = Tilemap.Cell(tile: row * 32 + column, palette: row % 8)
        }
    }
    var selection = MapSelection()
    selection.origin = MapCell(column: 29, row: 30)
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 86, height: 69)
    #expect(layout.columns == 5 && layout.rows == 4)
    try expectMapArea(mapAreaImage(of: cart, selection: selection, cursor: nil, layout: layout),
                      matchesGolden: "map-void-past-right-and-bottom-edges")
}

@Test func aLineBelongsToTheCellBeforeIt() {
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 0, height: 0)
    #expect([0, 17, 18, -1, -17, -18].map(layout.cell(at:)) == [0, 0, 1, -1, -1, -2])
}

@Test func panKeepsTheGrabbedCellUnderThePointer() {
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 86, height: 69)
    let grabbed = MapCell(column: 10, row: 7)
    #expect(panOrigin(grabbing: grabbed, atX: 3 * 17 + 5, y: 17 + 5, in: layout) == MapCell(column: 7, row: 6))
    #expect(panOrigin(grabbing: grabbed, atX: -5, y: 0, in: layout) == MapCell(column: 11, row: 7))
}

@Test func mapCursorIsRingedWhereItIsShown() throws {
    var selection = MapSelection()
    selection.cursor = MapCell(column: 1, row: 1)
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 52, height: 52)
    let image = mapAreaImage(of: cartWithPalettesAndFlips(in: \.backMap), selection: selection,
                             cursor: selection.cursor, layout: layout)
    try expectMapArea(image, matchesGolden: "map-cursor-ring")
}
