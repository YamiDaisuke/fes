import Console

public enum SoundTool: String, CaseIterable {
    case drawNotes = "draw-notes"
    case drawVolume = "draw-volume"
    case erase
    case drawWave = "draw-wave"
}

extension SoundGraphLayout {
    private var lowestBarLine: Int { height - 2 }

    public func canStart(_ tool: SoundTool, atY y: Int) -> Bool {
        switch tool {
        case .drawNotes: y < effectsTop
        case .drawVolume: y >= volumesTop
        case .erase, .drawWave: true
        }
    }

    public func point(atX x: Int, y: Int, for tool: SoundTool, showing notes: Range<Int>) -> ArtPoint {
        let step = Int((Double(x) / Double(columnWidth)).rounded(.down))
        switch tool {
        case .drawNotes:
            let note = notes.upperBound - 1 - y / noteHeight
            return ArtPoint(x: step, y: min(max(note, notes.lowerBound), notes.upperBound - 1))
        case .drawVolume:
            let volume = y > lowestBarLine ? 0 : (lowestBarLine - y) / volumeLevelHeight + 1
            return ArtPoint(x: step, y: min(volume, loudestVolume))
        case .erase:
            return ArtPoint(x: step, y: 0)
        case .drawWave:
            return ArtPoint(x: step, y: min(max(highestWaveLevel - y / waveLevelHeight, 0), highestWaveLevel))
        }
    }
}

extension SoundEffect {
    @discardableResult
    public mutating func draw(_ tool: SoundTool, with brush: Step, from start: ArtPoint, to end: ArtPoint) -> ArtPoint? {
        let points = linePoints(from: start, to: end).filter { steps.indices.contains($0.x) }
        for point in points {
            switch tool {
            case .drawNotes:
                let volumeBefore = steps[point.x].volume
                steps[point.x] = brush
                steps[point.x].note = UInt8(point.y)
                if volumeBefore > 0 {
                    steps[point.x].volume = volumeBefore
                }
            case .drawVolume:
                let neverHadANote = steps[point.x] == Step()
                if neverHadANote && point.y > 0 {
                    steps[point.x].note = UInt8(c4)
                }
                steps[point.x].volume = UInt8(point.y)
            case .erase:
                steps[point.x].volume = 0
            case .drawWave:
                break
            }
        }
        return points.last
    }
}

extension WaveShape {
    mutating func draw(from start: ArtPoint, to end: ArtPoint) -> ArtPoint? {
        let points = linePoints(from: start, to: end).filter { heights.indices.contains($0.x) }
        for point in points {
            heights[point.x] = UInt8(point.y)
        }
        return points.last
    }
}

extension CartSounds {
    @discardableResult
    public mutating func draw(
        _ tool: SoundTool, onSoundEffect number: Int, with brush: SoundEffect.Step, from start: ArtPoint, to end: ArtPoint
    ) -> ArtPoint? {
        if tool == .drawWave {
            return waveShapes[Int(brush.tone)].draw(from: start, to: end)
        }
        return soundEffects[number].draw(tool, with: brush, from: start, to: end)
    }
}
