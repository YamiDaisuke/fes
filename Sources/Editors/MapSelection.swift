import Console
import Storage

public enum MapLayer: String, CaseIterable {
    case back, front, window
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
    public var tile = 0
    public var zoom = 2
    public var origin = MapCell(column: 0, row: 0)

    public init() {}
}

extension Cart {
    public func tilemap(of layer: MapLayer) -> Tilemap {
        switch layer {
        case .back: backMap
        case .front: frontMap
        case .window: windowMap
        }
    }
}
