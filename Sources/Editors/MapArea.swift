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
    let selectedIndex = MapLayer.allCases.firstIndex(of: selection.layer)!
    let layersTopFirst = selection.showsLayersBeneath
        ? Array(MapLayer.allCases[...selectedIndex].reversed())
        : [selection.layer]
    let mapsTopFirst = layersTopFirst.map { (map: cart.tilemap(of: $0), emptyIsSeeThrough: $0 != .back) }
    let colors = (0..<PaletteBank.paletteCount).map { cart.previewColors(bank: .background, palette: $0) }
    let origin = selection.origin
    let shownColumns = min(layout.columns, map.columns - origin.column)
    let shownRows = min(layout.rows, map.rows - origin.row)
    let size = TileBank.tileSize

    for row in 0..<shownRows {
        for column in 0..<shownColumns {
            let left = layout.origin(ofCell: column)
            let top = layout.origin(ofCell: row)
            for y in 0..<size {
                for x in 0..<size {
                    let mapX = (origin.column + column) * size + x
                    let mapY = (origin.row + row) * size + y
                    var color: Color?
                    for layer in mapsTopFirst {
                        if let shown = layer.map.shownPixel(
                            atX: mapX, y: mapY, tiles: cart.backgroundTiles, emptyIsSeeThrough: layer.emptyIsSeeThrough
                        ) {
                            color = colors[shown.palette][shown.colorIndex]
                            break
                        }
                    }
                    image.fillArtPixel(x: left + x * layout.zoom, y: top + y * layout.zoom, zoom: layout.zoom, color: color)
                }
            }
        }
    }

    let voidLeft = layout.origin(ofCell: shownColumns)
    let voidTop = layout.origin(ofCell: shownRows)
    image.fill(x: voidLeft, y: 0, width: image.width - voidLeft, height: image.height, color: voidColor)
    image.fill(x: 0, y: voidTop, width: image.width, height: image.height - voidTop, color: voidColor)

    if selection.layer == .window {
        image.ringSelection(left: layout.origin(ofCell: -origin.column) - 1, top: layout.origin(ofCell: -origin.row) - 1,
                            width: Screen.width / size * (layout.cellSide + 1) + 1,
                            height: Screen.height / size * (layout.cellSide + 1) + 1)
    }

    if let cursor {
        let column = cursor.column - origin.column
        let row = cursor.row - origin.row
        if (0..<layout.columns).contains(column) && (0..<layout.rows).contains(row) {
            image.ringSelection(left: layout.origin(ofCell: column) - 1, top: layout.origin(ofCell: row) - 1,
                                width: layout.cellSide + 2, height: layout.cellSide + 2)
        }
    }
    return image
}
