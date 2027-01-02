import Console

public let loudestVolume = 15
private let volumeStripLines = 2
private let stepsPerBeat = 4
private let outsideMarkHeight = 2
private let loopLineWidth = 2
private let effectMarkZoom = 2
private let effectMarkMargin = 2
private let effectRowHeight = 1 + effectMarkMargin + effectMarkSide * effectMarkZoom + effectMarkMargin

public struct SoundGraphLayout: Sendable {
    let columnWidth: Int
    let noteHeight: Int
    let waveLevelHeight: Int

    public init(fittingWidth width: Int, height: Int) {
        columnWidth = max(2, (width - 1) / SoundEffect.stepCount)
        let heightInHalfNotes = shownNoteCount * 2 + loudestVolume
        noteHeight = max(2, (height - effectRowHeight - volumeStripLines) * 2 / heightInHalfNotes)
        waveLevelHeight = max(2, (height - 1) / (highestWaveLevel + 1))
    }

    var volumeLevelHeight: Int { noteHeight / 2 }
    var effectsTop: Int { shownNoteCount * noteHeight }
    var volumesTop: Int { effectsTop + effectRowHeight }
    var width: Int { SoundEffect.stepCount * columnWidth + 1 }
    var height: Int { volumesTop + volumeStripLines + loudestVolume * volumeLevelHeight }
}

public func soundEffectGraphImage(
    of sound: SoundEffect, showing notes: Range<Int>, ringedStep: Int?, layout: SoundGraphLayout
) -> RGBAImage {
    var image = RGBAImage(width: layout.width, height: layout.height, color: graphBackgroundColor)
    image.drawGraphLines(notes: notes, layout: layout)
    for (index, step) in sound.steps.enumerated() where step.volume > 0 {
        image.drawStep(step, left: index * layout.columnWidth + 1, notes: notes, layout: layout)
    }
    if sound.loops {
        image.drawLoopBracket(from: Int(sound.loopStart), to: Int(sound.loopEnd), layout: layout)
    }
    if let ringedStep {
        image.ringSelection(left: ringedStep * layout.columnWidth, top: 0, width: layout.columnWidth + 1, height: layout.height)
    }
    return image
}

extension RGBAImage {
    fileprivate mutating func drawGraphLines(notes: Range<Int>, layout: SoundGraphLayout) {
        for (row, note) in notes.reversed().enumerated() {
            let isC = note % notesPerOctave == 0
            fill(x: 0, y: (row + 1) * layout.noteHeight, width: width, height: 1, color: isC ? gridLineColor : graphLineColor)
        }
        for step in 0...SoundEffect.stepCount {
            let startsBeat = step % stepsPerBeat == 0
            fill(x: step * layout.columnWidth, y: 0, width: 1, height: height, color: startsBeat ? gridLineColor : graphLineColor)
        }
        for y in [0, layout.effectsTop, layout.volumesTop, height - 1] {
            fill(x: 0, y: y, width: width, height: 1, color: gridLineColor)
        }
    }

    fileprivate mutating func drawStep(_ step: SoundEffect.Step, left: Int, notes: Range<Int>, layout: SoundGraphLayout) {
        let width = layout.columnWidth - 1
        let color = toneColors[Int(step.tone)]

        let note = Int(step.note)
        if note >= notes.upperBound {
            fill(x: left, y: 1, width: width, height: outsideMarkHeight, color: color)
        } else if note < notes.lowerBound {
            fill(x: left, y: layout.effectsTop - outsideMarkHeight, width: width, height: outsideMarkHeight, color: color)
        } else {
            let row = notes.upperBound - 1 - note
            fill(x: left, y: row * layout.noteHeight + 1, width: width, height: layout.noteHeight - 1, color: color)
        }

        let markLeft = left + (width - effectMarkSide * effectMarkZoom) / 2
        drawMark(of: step.effect, x: markLeft, y: layout.effectsTop + 1 + effectMarkMargin)

        let barHeight = Int(step.volume) * layout.volumeLevelHeight
        fill(x: left, y: height - 1 - barHeight, width: width, height: barHeight, color: color)
    }

    fileprivate mutating func drawLoopBracket(from start: Int, to end: Int, layout: SoundGraphLayout) {
        let left = start * layout.columnWidth
        let right = end * layout.columnWidth + 1
        fill(x: left, y: layout.volumesTop - loopLineWidth, width: right - left, height: loopLineWidth, color: loopBracketColor)
        for side in [left, right - loopLineWidth] {
            fill(x: side, y: layout.effectsTop + 1, width: loopLineWidth, height: effectRowHeight - 1, color: loopBracketColor)
        }
    }

    private mutating func drawMark(of effect: SoundEffect.Effect, x: Int, y: Int) {
        for (row, line) in effect.mark.enumerated() {
            for (column, pixel) in line.enumerated() where pixel == "#" {
                fill(x: x + column * effectMarkZoom, y: y + row * effectMarkZoom,
                     width: effectMarkZoom, height: effectMarkZoom, color: effectMarkColor)
            }
        }
    }
}
