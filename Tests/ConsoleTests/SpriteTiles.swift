import Console

let cornerTriangle = 1
let solid = 2

func frameWithSpriteTiles(_ ppu: PPU) -> Framebuffer {
    var ppu = ppu
    for y in 0..<TileBank.tileSize {
        for x in 0..<TileBank.tileSize {
            ppu.spriteTiles.setPixel(tile: cornerTriangle, x: x, y: y, color: x + y < 7 ? x + 1 : 0)
            ppu.spriteTiles.setPixel(tile: solid, x: x, y: y, color: 7)
        }
    }
    var frame = Framebuffer()
    ppu.render(into: &frame)
    return frame
}
