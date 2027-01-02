import Console

let problemColor = Color(rgb: 0xff3030)

// These mirror tokens in web/style.css by hand (decision 051).
let gridLineColor = Color(rgb: 0x7a6e9a)
let tileBorderColor = Color(rgb: 0x2a2438)
let selectionOutsideColor = Color(rgb: 0x2a2438)
let selectionInsideColor = Color(rgb: 0xffe9a8)
let checkerLightColor = Color(rgb: 0xece7f5)
let checkerDarkColor = Color(rgb: 0xa79bc4)
let voidColor = Color(rgb: 0x2a2438)
let graphBackgroundColor = Color(rgb: 0x1c1a26)
let graphLineColor = Color(rgb: 0x3a3350)
let loopBracketColor = Color(rgb: 0x6dba9b)
let effectMarkColor = Color(rgb: 0xece7f5)
let toneColors = [0xa8e6cf, 0xa9d8f5, 0xf7b7d8, 0xffb3a7, 0xffe9a8, 0xcfc6e0, 0x6dba9b, 0x74a8cc].map(Color.init(rgb:))

extension RGBAImage {
    mutating func fillArtPixel(x: Int, y: Int, zoom: Int, color: Color?) {
        guard let color else {
            fillChecker(x: x, y: y, zoom: zoom)
            return
        }
        fill(x: x, y: y, width: zoom, height: zoom, color: color)
    }

    mutating func ringSquares(column: Int, row: Int, count: Int, color: Color, in layout: GridLayout) {
        let side = count * (layout.squareSide + 1) + 1
        ring(left: layout.origin(ofSquare: column) - 1, top: layout.origin(ofSquare: row) - 1,
             width: side, height: side, color: color)
    }

    mutating func ringSelection(column: Int, row: Int, count: Int, in layout: GridLayout) {
        let side = count * (layout.squareSide + 1) + 1
        ringSelection(left: layout.origin(ofSquare: column) - 1, top: layout.origin(ofSquare: row) - 1,
                      width: side, height: side)
    }

    mutating func ringSelection(left: Int, top: Int, width: Int, height: Int) {
        ring(left: left, top: top, width: width, height: height, color: selectionOutsideColor)
        ring(left: left + 1, top: top + 1, width: width - 2, height: height - 2, color: selectionInsideColor)
    }

    private mutating func ring(left: Int, top: Int, width: Int, height: Int, color: Color) {
        fill(x: left, y: top, width: width, height: 1, color: color)
        fill(x: left, y: top + height - 1, width: width, height: 1, color: color)
        fill(x: left, y: top, width: 1, height: height, color: color)
        fill(x: left + width - 1, y: top, width: 1, height: height, color: color)
    }

    private mutating func fillChecker(x: Int, y: Int, zoom: Int) {
        let half = zoom / 2
        fill(x: x, y: y, width: zoom, height: zoom, color: checkerLightColor)
        fill(x: x + half, y: y, width: zoom - half, height: half, color: checkerDarkColor)
        fill(x: x, y: y + half, width: half, height: zoom - half, color: checkerDarkColor)
    }
}
