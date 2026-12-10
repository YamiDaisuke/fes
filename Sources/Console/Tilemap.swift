public struct Tilemap: Equatable {
    public static let sides = [32, 64, 128]

    public struct Cell: Equatable {
        public var tile: Int
        public var palette: Int
        public var isFlippedHorizontally: Bool
        public var isFlippedVertically: Bool

        public init(tile: Int, palette: Int, isFlippedHorizontally: Bool = false, isFlippedVertically: Bool = false) {
            self.tile = tile
            self.palette = palette
            self.isFlippedHorizontally = isFlippedHorizontally
            self.isFlippedVertically = isFlippedVertically
        }
    }

    public let columns: Int
    public let rows: Int
    private var cells: [Cell]

    public init?(columns: Int, rows: Int) {
        guard Self.sides.contains(columns), Self.sides.contains(rows) else { return nil }
        self.columns = columns
        self.rows = rows
        cells = [Cell](repeating: Cell(tile: 0, palette: 0), count: columns * rows)
    }

    public init() {
        self.init(columns: 32, rows: 32)!
    }

    public subscript(column column: Int, row row: Int) -> Cell {
        get { cells[cellIndex(column, row)] }
        set {
            var cell = newValue
            cell.tile &= 0xFF
            cell.palette &= 0b111
            cells[cellIndex(column, row)] = cell
        }
    }

    public func resized(columns newColumns: Int, rows newRows: Int) -> Tilemap? {
        guard var resized = Tilemap(columns: newColumns, rows: newRows) else { return nil }
        for row in 0..<min(rows, newRows) {
            for column in 0..<min(columns, newColumns) {
                resized[column: column, row: row] = self[column: column, row: row]
            }
        }
        return resized
    }

    private func cellIndex(_ column: Int, _ row: Int) -> Int {
        (row & (rows - 1)) * columns + (column & (columns - 1))
    }
}
