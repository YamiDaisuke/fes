import Console

let highestWaveLevel = 15
private let barsPerLighterLine = 8

public func waveShapeGraphImage(of shape: WaveShape, wave: Int, layout: SoundGraphLayout) -> RGBAImage {
    let levelCount = highestWaveLevel + 1
    let levelHeight = layout.waveLevelHeight
    let bottomLine = levelCount * levelHeight
    var image = RGBAImage(width: layout.width, height: bottomLine + 1, color: graphBackgroundColor)
    for line in 0...levelCount {
        let isEdgeOrMiddle = line % (levelCount / 2) == 0
        image.fill(x: 0, y: line * levelHeight, width: image.width, height: 1, color: isEdgeOrMiddle ? gridLineColor : graphLineColor)
    }
    for line in 0...shape.heights.count {
        let isLighter = line % barsPerLighterLine == 0
        image.fill(x: line * layout.columnWidth, y: 0, width: 1, height: image.height, color: isLighter ? gridLineColor : graphLineColor)
    }
    for (bar, height) in shape.heights.enumerated() {
        let top = (highestWaveLevel - Int(height)) * levelHeight + 1
        image.fill(x: bar * layout.columnWidth + 1, y: top, width: layout.columnWidth - 1, height: bottomLine - top, color: toneColors[wave])
    }
    return image
}
