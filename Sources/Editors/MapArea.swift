import Console
import Storage

public struct MapAreaLayout: Equatable {
    public static let zooms = [2, 3, 4]

    public let zoom: Int
    public let columns: Int
    public let rows: Int

    public init(zoom: Int, fittingWidth width: Int, height: Int) {
        self.zoom = zoom
        let step = TileBank.tileSize * zoom + 1
        columns = (width - 1) / step
        rows = (height - 1) / step
    }

    public var cellSide: Int { TileBank.tileSize * zoom }
    public var width: Int { columns * (cellSide + 1) + 1 }
    public var height: Int { rows * (cellSide + 1) + 1 }

    public func origin(ofCell index: Int) -> Int {
        1 + index * (cellSide + 1)
    }

    public func cell(at position: Int) -> Int {
        let step = cellSide + 1
        return position < 0 ? (position + 1) / step - 1 : max(position - 1, 0) / step
    }
}

public func panOrigin(grabbing cell: MapCell, atX x: Int, y: Int, in layout: MapAreaLayout) -> MapCell {
    MapCell(column: cell.column - layout.cell(at: x), row: cell.row - layout.cell(at: y))
}

public func mapAreaImage(of cart: Cart, selection: MapSelection, cursor: MapCell?, layout: MapAreaLayout) -> RGBAImage {
    var image = RGBAImage(width: layout.width, height: layout.height, color: gridLineColor)
    let map = cart.tilemap(of: selection.layer)
    let colors = (0..<PaletteBank.paletteCount).map { cart.previewColors(bank: .background, palette: $0) }
    let origin = selection.origin
    let shownColumns = min(layout.columns, map.columns - origin.column)
    let shownRows = min(layout.rows, map.rows - origin.row)
    let lastPixel = TileBank.tileSize - 1

    for row in 0..<shownRows {
        for column in 0..<shownColumns {
            let cell = map[column: origin.column + column, row: origin.row + row]
            let left = layout.origin(ofCell: column)
            let top = layout.origin(ofCell: row)
            for y in 0...lastPixel {
                for x in 0...lastPixel {
                    let index = cart.backgroundTiles.colorIndex(
                        tile: cell.tile,
                        x: cell.isFlippedHorizontally ? lastPixel - x : x,
                        y: cell.isFlippedVertically ? lastPixel - y : y)
                    let isSeeThrough = selection.layer != .back && (cell.tile == 0 || index == 0)
                    image.fillArtPixel(x: left + x * layout.zoom, y: top + y * layout.zoom, zoom: layout.zoom,
                                       color: isSeeThrough ? nil : colors[cell.palette][index])
                }
            }
        }
    }

    let voidLeft = layout.origin(ofCell: shownColumns)
    let voidTop = layout.origin(ofCell: shownRows)
    image.fill(x: voidLeft, y: 0, width: image.width - voidLeft, height: image.height, color: voidColor)
    image.fill(x: 0, y: voidTop, width: image.width, height: image.height - voidTop, color: voidColor)

    if let cursor {
        let column = cursor.column - origin.column
        let row = cursor.row - origin.row
        if (0..<layout.columns).contains(column) && (0..<layout.rows).contains(row) {
            image.ringSelection(left: layout.origin(ofCell: column) - 1, top: layout.origin(ofCell: row) - 1,
                                side: layout.cellSide + 2)
        }
    }
    return image
}
