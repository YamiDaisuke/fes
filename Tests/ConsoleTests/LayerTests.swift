import Console
import GoldenImage
import Testing

private let holedBlock = 8
private let windowTile = 9

private func ppuWithLayerTiles() -> PPU {
    var ppu = ppuWithPatternBackground()
    for y in 0..<TileBank.tileSize {
        for x in 0..<TileBank.tileSize {
            let isInHole = (2...5).contains(x) && (2...5).contains(y)
            ppu.backgroundTiles.setPixel(tile: holedBlock, x: x, y: y, color: isInHole ? 0 : 5)
            ppu.backgroundTiles.setPixel(tile: windowTile, x: x, y: y, color: x == 7 ? 0 : (x < y ? 3 : 6))
        }
    }
    return ppu
}

private func fillFrontWithCheckerboard(_ ppu: inout PPU) {
    for row in 0..<ppu.front.rows {
        for column in 0..<ppu.front.columns {
            let tile = (column + row) % 2 == 0 ? holedBlock : 0
            ppu.front[column: column, row: row] = Tilemap.Cell(tile: tile, palette: 6)
        }
    }
}

private func frame(_ ppu: PPU) -> Framebuffer {
    var frame = Framebuffer()
    ppu.render(into: &frame)
    return frame
}

@Test func frontLayerDrawsOverTheBackExceptItsHolesAndEmptyCells() throws {
    var ppu = ppuWithLayerTiles()
    ppu.backScrollX = 13
    ppu.backScrollY = 21
    fillFrontWithCheckerboard(&ppu)
    ppu.frontScrollX = -5
    ppu.frontScrollY = 3
    try expectFrameMatchesGolden(frame(ppu), named: "layers-front-over-back")
}

@Test func frontLayerOfTileZeroLeavesTheBackUnchanged() throws {
    var ppu = ppuWithPatternBackground()
    ppu.backScrollX = 13
    ppu.backScrollY = 21
    for row in 0..<ppu.front.rows {
        for column in 0..<ppu.front.columns {
            let isFlipped = (column + row) % 2 == 0
            ppu.front[column: column, row: row] = Tilemap.Cell(
                tile: 0, palette: 5, isFlippedHorizontally: isFlipped, isFlippedVertically: isFlipped)
        }
    }
    ppu.frontScrollX = 7
    ppu.frontScrollY = 3
    try expectFrameMatchesGolden(frame(ppu), named: "background-scrolled")
}

@Test func behindSpritesShowOnlyWhereBothLayersAreSeeThrough() throws {
    var ppu = ppuWithLayerTiles()
    fillFrontWithCheckerboard(&ppu)
    ppu.frontScrollX = 4
    ppu.frontScrollY = 4
    for (slot, (x, y)) in [(40, 40), (48, 40), (40, 48), (48, 48)].enumerated() {
        ppu.sprites[slot] = Sprite(x: x, y: y, tile: solid, palette: 2, isBehindBackground: true)
    }
    ppu.sprites[4] = Sprite(x: 52, y: 52, tile: solid, palette: 7)
    try expectFrameMatchesGolden(frameWithSpriteTiles(ppu), named: "layers-sprite-priority")
}

@Test func windowDrawsOverSpritesAndIsCutNotWrapped() throws {
    var ppu = ppuWithLayerTiles()
    ppu.backScrollX = 13
    ppu.backScrollY = 21
    for column in 0..<ppu.window.columns {
        for row in 0...2 {
            ppu.window[column: column, row: row] = Tilemap.Cell(tile: column == 3 ? 0 : windowTile, palette: 2)
        }
        ppu.window[column: column, row: 31] = Tilemap.Cell(tile: windowTile, palette: 2)
    }
    ppu.windowX = -20
    ppu.windowY = 100
    ppu.sprites[0] = Sprite(x: 40, y: 96, tile: solid, palette: 7)
    try expectFrameMatchesGolden(frameWithSpriteTiles(ppu), named: "window-over-sprites")
}

@Test func windowPastTheScreenEdgeDrawsNothingAtAnyPosition() {
    let withoutWindow = ppuWithLayerTiles()
    var withWindow = withoutWindow
    for row in 0..<withWindow.window.rows {
        for column in 0..<withWindow.window.columns {
            withWindow.window[column: column, row: row] = Tilemap.Cell(tile: holedBlock, palette: 2)
        }
    }
    let offScreenPositions = [
        (-256, 0), (192, 0), (0, -256), (0, 144), (Int.min, 0), (Int.max, 0), (0, Int.min), (0, Int.max),
    ]
    for (x, y) in offScreenPositions {
        withWindow.windowX = x
        withWindow.windowY = y
        #expect(frame(withWindow) == frame(withoutWindow), "window at \(x), \(y)")
    }
    withWindow.windowX = -255
    withWindow.windowY = 0
    #expect(frame(withWindow) != frame(withoutWindow))
}
