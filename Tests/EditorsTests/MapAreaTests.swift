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

private func cartWithPalettesAndFlips(in layer: MapLayer) -> Cart {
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
    switch layer {
    case .back: cart.backMap = map
    case .front: cart.frontMap = map
    case .window: cart.windowMap = map
    }
    return cart
}

private func expectMapArea(_ image: RGBAImage, matchesGolden name: String) throws {
    try expectImageMatchesGolden(rgba: image.rgba, width: image.width, height: image.height, named: name)
}

@Test func backLayerDrawsEveryTileAndColorInItsPaletteAndFlips() throws {
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 69, height: 35)
    let image = mapAreaImage(of: cartWithPalettesAndFlips(in: .back), selection: MapSelection(), layout: layout)
    try expectMapArea(image, matchesGolden: "map-back-palettes-and-flips-zoom-2")
}

@Test func frontLayerDrawsTileZeroAndColorZeroAsChecker() throws {
    var selection = MapSelection()
    selection.layer = .front
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 69, height: 35)
    let image = mapAreaImage(of: cartWithPalettesAndFlips(in: .front), selection: selection, layout: layout)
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
    try expectMapArea(mapAreaImage(of: cart, selection: selection, layout: layout),
                      matchesGolden: "map-void-past-right-and-bottom-edges")
}
