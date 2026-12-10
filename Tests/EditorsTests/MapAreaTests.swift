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

private func cartWithThreeVariedLayers() -> Cart {
    var cart = cartWithPatternTiles()
    for palette in 0..<PaletteBank.paletteCount {
        for index in 0..<PaletteBank.colorsPerPalette {
            cart.backgroundPalettes.setMainPaletteIndex(palette * 8 + index, palette: palette, index: index)
        }
    }
    for row in 0..<32 {
        for column in 0..<32 {
            cart.backMap[column: column, row: row] = Tilemap.Cell(
                tile: (column * 7 + row * 3) % 256, palette: (column + row) % 8,
                isFlippedHorizontally: column % 3 == 0, isFlippedVertically: row % 2 == 0)
            cart.windowMap[column: column, row: row] = Tilemap.Cell(
                tile: (column * row) % 4 == 0 ? 0 : column + row, palette: (column * 5 + row) % 8,
                isFlippedHorizontally: row % 4 == 0)
        }
    }
    cart.frontMap = Tilemap(columns: 64, rows: 32)!
    for row in 0..<32 {
        for column in 0..<64 {
            cart.frontMap[column: column, row: row] = Tilemap.Cell(
                tile: (column + row) % 5 == 0 ? 0 : (column * 5 + row) % 256, palette: (column * 3 + row) % 8,
                isFlippedHorizontally: row % 3 == 0, isFlippedVertically: column % 2 == 0)
        }
    }
    return cart
}

private func expectMapArea(_ image: RGBAImage, layout: MapAreaLayout, matches frame: Framebuffer, skippingFirstRowAndColumn: Bool) {
    var mismatches = 0
    for y in 0..<Screen.height {
        for x in 0..<Screen.width {
            if skippingFirstRowAndColumn && (x == 0 || y == 0) { continue }
            let imageX = layout.origin(ofCell: x / 8) + (x % 8) * layout.zoom
            let imageY = layout.origin(ofCell: y / 8) + (y % 8) * layout.zoom
            let imageOffset = (imageY * image.width + imageX) * 4
            let frameOffset = (y * Screen.width + x) * 4
            if image.rgba[imageOffset..<(imageOffset + 3)] != frame.rgba[frameOffset..<(frameOffset + 3)] {
                mismatches += 1
            }
        }
    }
    #expect(mismatches == 0)
}

@Test func frontWithLayersBeneathShowsWhatTheGameShowsScrolledThere() {
    let cart = cartWithThreeVariedLayers()
    var selection = MapSelection()
    selection.layer = .front
    selection.showsLayersBeneath = true
    selection.origin = MapCell(column: 20, row: 3)
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 24 * 17 + 1, height: 18 * 17 + 1)

    var ppu = cart.ppu
    ppu.window = Tilemap()
    ppu.backScrollX = 160
    ppu.backScrollY = 24
    ppu.frontScrollX = 160
    ppu.frontScrollY = 24
    var frame = Framebuffer()
    ppu.render(into: &frame)

    expectMapArea(mapAreaImage(of: cart, selection: selection, cursor: nil, layout: layout),
                  layout: layout, matches: frame, skippingFirstRowAndColumn: false)
}

@Test func windowWithLayersBeneathShowsWhatTheGameShowsAtMapTwoZeroZero() {
    let cart = cartWithThreeVariedLayers()
    var selection = MapSelection()
    selection.layer = .window
    selection.showsLayersBeneath = true
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 24 * 17 + 1, height: 18 * 17 + 1)

    var frame = Framebuffer()
    cart.ppu.render(into: &frame)

    expectMapArea(mapAreaImage(of: cart, selection: selection, cursor: nil, layout: layout),
                  layout: layout, matches: frame, skippingFirstRowAndColumn: true)
}

@Test func frontWithLayersBeneathShowsTheBackThroughItsEmptyPixels() throws {
    var cart = cartWithPalettesAndFlips(in: \.frontMap)
    for row in 0..<32 {
        for column in 0..<32 {
            cart.backMap[column: column, row: row] = Tilemap.Cell(tile: 40 + column + row, palette: 4)
        }
    }
    var selection = MapSelection()
    selection.layer = .front
    selection.showsLayersBeneath = true
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 69, height: 35)
    try expectMapArea(mapAreaImage(of: cart, selection: selection, cursor: nil, layout: layout),
                      matchesGolden: "map-layers-beneath-front")
}

@Test func windowShowsARingAroundTheScreensCells() throws {
    var cart = cartWithPalettesAndFlips(in: \.windowMap)
    cart.windowMap[column: 23, row: 17] = Tilemap.Cell(tile: 17, palette: 5)
    var selection = MapSelection()
    selection.layer = .window
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 26 * 17 + 1, height: 20 * 17 + 1)
    try expectMapArea(mapAreaImage(of: cart, selection: selection, cursor: nil, layout: layout),
                      matchesGolden: "map-window-screen-ring")
}

@Test func screenRingIsClippedToTheView() {
    var selection = MapSelection()
    selection.layer = .window
    selection.origin = MapCell(column: 20, row: 10)
    let layout = MapAreaLayout(zoom: 2, fittingWidth: 8 * 17 + 1, height: 10 * 17 + 1)
    let image = mapAreaImage(of: cartWithPatternTiles(), selection: selection, cursor: nil, layout: layout)

    func rgb(x: Int, y: Int) -> Color {
        let offset = (y * image.width + x) * 4
        return Color(red: image.rgba[offset], green: image.rgba[offset + 1], blue: image.rgba[offset + 2])
    }
    let ink = Color(rgb: 0x2a2438)
    let butter = Color(rgb: 0xffe9a8)
    let rightEdge = layout.origin(ofCell: 4) - 1
    let bottomEdge = layout.origin(ofCell: 8) - 1
    let insideRowOne = layout.origin(ofCell: 1) + 3
    #expect(rgb(x: rightEdge, y: insideRowOne) == ink)
    #expect(rgb(x: rightEdge - 1, y: insideRowOne) == butter)
    #expect(rgb(x: insideRowOne, y: bottomEdge) == ink)
    #expect(rgb(x: insideRowOne, y: bottomEdge - 1) == butter)
}
