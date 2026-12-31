import Console

private let shapeCount = WaveShape.defaults.count
private let heightCount = WaveShape.defaults[0].heights.count

func waveShapesText(_ shapes: [WaveShape]) -> String {
    var bytes: [UInt8] = []
    for shape in shapes {
        bytes += shape.heights.map { hexDigits[Int($0)] }
        bytes.append(UInt8(ascii: "\n"))
    }
    return String(decoding: bytes, as: UTF8.self)
}

func parseWaveShapes(_ text: String, file: String) throws(CartFileError) -> [WaveShape] {
    var shapes: [WaveShape] = []
    for (index, line) in try textLines(text, count: shapeCount, file: file).enumerated() {
        guard line.count == heightCount else {
            throw CartFileError(
                file: file, line: index + 1, reason: "expected \(heightCount) hex digits, found \(line.count)")
        }
        var heights: [UInt8] = []
        for (column, character) in line.enumerated() {
            guard character.isASCII, let height = character.hexDigitValue else {
                throw CartFileError(
                    file: file, line: index + 1,
                    reason: "column \(column + 1): expected a height 0–f, found \(character)")
            }
            heights.append(UInt8(height))
        }
        shapes.append(WaveShape(heights: heights))
    }
    return shapes
}
