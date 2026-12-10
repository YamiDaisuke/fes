import Console
import Storage

public enum MapLayer: String, CaseIterable {
    case back, front, window
}

public enum MapTool: String, CaseIterable {
    case move, pencil, picker, eraser

    public var changesMap: Bool {
        switch self {
        case .pencil, .eraser: true
        case .move, .picker: false
        }
    }
}

public struct MapCell: Equatable {
    public var column: Int
    public var row: Int

    public init(column: Int, row: Int) {
        self.column = column
        self.row = row
    }
}

public struct MapSelection: Equatable {
    public var layer = MapLayer.back
    public var tool = MapTool.move
    public var brush = Tilemap.Cell(tile: 0, palette: 0)
    public var zoom = 2
    public var origin = MapCell(column: 0, row: 0)
    public var cursor = MapCell(column: 0, row: 0)
    public var showsLayersBeneath = false

    public init() {}

    public mutating func keepInside(_ map: Tilemap, layout: MapAreaLayout) {
        cursor = MapCell(column: min(max(cursor.column, 0), map.columns - 1),
                         row: min(max(cursor.row, 0), map.rows - 1))
        origin = MapCell(column: max(0, min(origin.column, map.columns - layout.columns)),
                         row: max(0, min(origin.row, map.rows - layout.rows)))
    }

    public mutating func scrollToCursor(in layout: MapAreaLayout) {
        origin = MapCell(column: min(max(origin.column, cursor.column - layout.columns + 1), cursor.column),
                         row: min(max(origin.row, cursor.row - layout.rows + 1), cursor.row))
    }
}

extension Cart {
    public func tilemap(of layer: MapLayer) -> Tilemap {
        switch layer {
        case .back: backMap
        case .front: frontMap
        case .window: windowMap
        }
    }

    public mutating func setTilemap(_ map: Tilemap, of layer: MapLayer) {
        switch layer {
        case .back: backMap = map
        case .front: frontMap = map
        case .window: windowMap = map
        }
    }
}
