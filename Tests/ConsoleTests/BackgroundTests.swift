import Console
import GoldenImage
import Testing

private func sceneFrame(scrollX: Int, scrollY: Int, columns: Int = 32) -> Framebuffer {
    var ppu = ppuWithPatternBackground(columns: columns)
    ppu.backScrollX = scrollX
    ppu.backScrollY = scrollY
    var frame = Framebuffer()
    ppu.render(into: &frame)
    return frame
}

@Test func unscrolledBackgroundMatchesGolden() throws {
    try expectFrameMatchesGolden(sceneFrame(scrollX: 0, scrollY: 0), named: "background-unscrolled")
}

@Test func scrolledBackgroundMatchesGolden() throws {
    try expectFrameMatchesGolden(sceneFrame(scrollX: 13, scrollY: 21), named: "background-scrolled")
}

@Test func backgroundWrapsAtTheMapEdges() throws {
    try expectFrameMatchesGolden(sceneFrame(scrollX: 200, scrollY: 180), named: "background-wrapping")
}

@Test func wideMapWrapsAtItsOwnWidth() throws {
    try expectFrameMatchesGolden(sceneFrame(scrollX: 416, scrollY: 0, columns: 64), named: "background-wide-wrapping")
}

@Test func flippedCellsMatchGolden() throws {
    var ppu = PPU()
    for y in 0..<8 {
        for x in 0..<8 {
            ppu.backgroundTiles.setPixel(tile: 1, x: x, y: y, color: x + y < 7 ? x + 1 : 0)
        }
    }
    let flips = [(false, false), (true, false), (false, true), (true, true)]
    for (column, (horizontally, vertically)) in zip([6, 10, 14, 18], flips) {
        ppu.back[column: column, row: 8] = Tilemap.Cell(
            tile: 1, palette: 7, isFlippedHorizontally: horizontally, isFlippedVertically: vertically)
    }
    ppu.backScrollX = 3
    ppu.backScrollY = 5
    var frame = Framebuffer()
    ppu.render(into: &frame)
    try expectFrameMatchesGolden(frame, named: "background-flips")
}

@Test func scrollingOnePixelRightShiftsTheFrameOnePixelLeft() {
    let unscrolled = sceneFrame(scrollX: 0, scrollY: 0).rgba
    let scrolled = sceneFrame(scrollX: 1, scrollY: 0).rgba
    let rowLength = Screen.width * 4
    for y in 0..<Screen.height {
        let row = y * rowLength
        #expect(scrolled[row..<(row + rowLength - 4)] == unscrolled[(row + 4)..<(row + rowLength)])
    }
}

@Test func negativeAndOversizedScrollWrapLikeTheirRemainder() {
    let remainder = sceneFrame(scrollX: 236, scrollY: 244)
    #expect(sceneFrame(scrollX: -20, scrollY: -12) == remainder)
    #expect(sceneFrame(scrollX: 492, scrollY: 500) == remainder)
}

@Test func extremeScrollWrapsInsteadOfOverflowing() {
    #expect(sceneFrame(scrollX: Int.max, scrollY: Int.max) == sceneFrame(scrollX: 255, scrollY: 255))
    #expect(sceneFrame(scrollX: Int.min, scrollY: Int.min) == sceneFrame(scrollX: 0, scrollY: 0))
}

@Test func framebufferStoresPixelsAsRGBARowMajor() {
    var frame = Framebuffer()
    frame.setPixel(x: 2, y: 1, to: Color(red: 10, green: 20, blue: 30))
    let offset = (1 * Screen.width + 2) * 4
    #expect(Array(frame.rgba[offset..<(offset + 4)]) == [10, 20, 30, 255])
}

@Test func ppuDrawsWithItsOwnMainPalette() {
    var ppu = PPU()
    ppu.mainPalette[0] = Color(rgb: 0x123456)
    var frame = Framebuffer()
    ppu.render(into: &frame)
    #expect(Array(frame.rgba[0..<4]) == [0x12, 0x34, 0x56, 255])
}
