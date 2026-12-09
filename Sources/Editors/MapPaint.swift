import Console

extension MapSelection {
    public func cell(atX x: Int, y: Int, in layout: MapAreaLayout) -> MapCell {
        MapCell(column: origin.column + layout.cell(at: x), row: origin.row + layout.cell(at: y))
    }

    public mutating func apply(_ tool: MapTool, from start: MapCell, to end: MapCell, on map: inout Tilemap,
                               shownIn layout: MapAreaLayout) {
        switch tool {
        case .move:
            break
        case .pencil:
            paint(brush, from: start, to: end, on: &map, shownIn: layout)
        case .picker:
            if shows(end, on: map, in: layout) {
                brush = map[column: end.column, row: end.row]
            }
        case .eraser:
            paint(Tilemap.Cell(tile: 0, palette: 0), from: start, to: end, on: &map, shownIn: layout)
        }
    }

    private func shows(_ cell: MapCell, on map: Tilemap, in layout: MapAreaLayout) -> Bool {
        (0..<map.columns).contains(cell.column) && (0..<map.rows).contains(cell.row)
            && (origin.column..<origin.column + layout.columns).contains(cell.column)
            && (origin.row..<origin.row + layout.rows).contains(cell.row)
    }

    private func paint(_ cell: Tilemap.Cell, from start: MapCell, to end: MapCell, on map: inout Tilemap,
                       shownIn layout: MapAreaLayout) {
        for point in linePoints(from: ArtPoint(x: start.column, y: start.row), to: ArtPoint(x: end.column, y: end.row)) {
            let mapCell = MapCell(column: point.x, row: point.y)
            if shows(mapCell, on: map, in: layout) {
                map[column: point.x, row: point.y] = cell
            }
        }
    }
}
