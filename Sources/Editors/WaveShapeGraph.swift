import Console

public let highestWaveLevel = 15
private let barsPerLighterLine = 8
private let widestRingInset = 3

public func waveShapeGraphImage(of shape: WaveShape, wave: Int, ringedBar: Int?, layout: SoundGraphLayout) -> RGBAImage {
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
    if let ringedBar {
        // Wave 4 has the ring's light color, so the ring's dark line has to lie inside the bar to show.
        let inset = min(widestRingInset, layout.columnWidth / 4)
        image.ringSelection(
            left: ringedBar * layout.columnWidth + inset, top: inset,
            width: layout.columnWidth + 1 - 2 * inset, height: image.height - 2 * inset)
    }
    return image
}

public func waveShapeKeyImage(of shape: WaveShape, wave: Int) -> RGBAImage {
    var image = RGBAImage(width: shape.heights.count, height: highestWaveLevel + 1, color: graphBackgroundColor)
    for (bar, height) in shape.heights.enumerated() {
        image.fill(x: bar, y: highestWaveLevel - Int(height), width: 1, height: Int(height) + 1, color: toneColors[wave])
    }
    return image
}
