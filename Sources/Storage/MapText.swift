import Console

private let allowedSides = "32, 64 or 128"

func mapText(_ map: Tilemap) -> String {
    var bytes: [UInt8] = []
    bytes.reserveCapacity(map.rows * map.columns * 5)
    for row in 0..<map.rows {
        for column in 0..<map.columns {
            let cell = map[column: column, row: row]
            let flip = (cell.isFlippedHorizontally ? 1 : 0) + (cell.isFlippedVertically ? 2 : 0)
            bytes.append(hexDigits[cell.tile >> 4])
            bytes.append(hexDigits[cell.tile & 0xF])
            bytes.append(hexDigits[cell.palette])
            bytes.append(hexDigits[flip])
            bytes.append(UInt8(ascii: column == map.columns - 1 ? "\n" : " "))
        }
    }
    return String(decoding: bytes, as: UTF8.self)
}

func parseMap(_ text: String, file: String) throws(CartFileError) -> Tilemap {
    let lines = try textLines(text, file: file)
    guard Tilemap.sides.contains(lines.count) else {
        throw CartFileError(file: file, reason: "\(counted(lines.count, "row")); a layer is \(allowedSides) cells high")
    }
    let columns = lines[0].split(separator: " ", omittingEmptySubsequences: false).count
    guard var map = Tilemap(columns: columns, rows: lines.count) else {
        throw CartFileError(file: file, reason: "\(counted(columns, "column")); a layer is \(allowedSides) cells wide")
    }
    for (row, line) in lines.enumerated() {
        let cells = try spaceSeparatedFields(line, count: columns, file: file, lineNumber: row + 1, what: "cells")
        for (column, text) in cells.enumerated() {
            guard let cell = parseCell(text) else {
                throw CartFileError(
                    file: file, line: row + 1,
                    reason: "cell \(column + 1): expected two hex digits of tile, a palette 0–7 and a flip 0–3, found \(text)")
            }
            map[column: column, row: row] = cell
        }
    }
    return map
}

private func counted(_ count: Int, _ noun: String) -> String {
    count == 1 ? "1 \(noun)" : "\(count) \(noun)s"
}

private func parseCell(_ text: Substring) -> Tilemap.Cell? {
    guard text.count == 4,
        let tile = hexValue(text.prefix(2)),
        let palette = Int(text.dropFirst(2).prefix(1)), (0..<PaletteBank.paletteCount).contains(palette),
        let flip = Int(text.suffix(1)), (0...3).contains(flip)
    else {
        return nil
    }
    return Tilemap.Cell(tile: tile, palette: palette, isFlippedHorizontally: flip & 1 != 0, isFlippedVertically: flip & 2 != 0)
}

func parseOlderFormatMap(_ text: String, file: String) throws(CartFileError) -> Tilemap {
    var map = Tilemap()
    for (row, line) in try textLines(text, count: map.rows, file: file).enumerated() {
        let cells = try spaceSeparatedFields(line, count: map.columns, file: file, lineNumber: row + 1, what: "cells")
        for (column, cell) in cells.enumerated() {
            guard cell.count == 3,
                let tile = hexValue(cell.prefix(2)),
                let palette = Int(cell.suffix(1)), (0..<PaletteBank.paletteCount).contains(palette)
            else {
                throw CartFileError(
                    file: file, line: row + 1,
                    reason: "cell \(column + 1): expected two hex digits of tile and a palette 0–7, found \(cell)")
            }
            map[column: column, row: row] = Tilemap.Cell(tile: tile, palette: palette)
        }
    }
    return map
}
