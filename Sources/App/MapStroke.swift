import Console
import Editors
import JavaScriptKit

private struct MapStroke {
    let tool: MapTool
    let layer: MapLayer
    let mapsBefore: CartMaps
    var lastCell: MapCell
}

nonisolated(unsafe) private var stroke: MapStroke?

nonisolated(unsafe) let mapStroked = JSClosure { arguments in
    switch string(from: arguments[0]) {
    case "start":
        if shownView == .map, let layout = shownMapLayout, let position = strokePositions(arguments[1])?.first {
            leaveCellControls()
            if mapSelection.tool == .move {
                grabMap(at: position, in: layout)
            } else {
                let layer = mapSelection.layer
                stroke = MapStroke(
                    tool: mapSelection.tool, layer: layer, mapsBefore: cart.maps,
                    lastCell: mapSelection.cell(atX: position.x, y: position.y, in: layout))
                continueStroke(to: [position])
            }
        }
    case "move":
        if let positions = strokePositions(arguments[1]) {
            if stroke != nil {
                continueStroke(to: positions)
            } else if let position = positions.last {
                dragMap(to: position)
            }
        }
    case "end":
        releaseMap()
        finishStroke()
    case "cancel":
        releaseMap()
        if let stroke, stroke.tool.changesMap {
            cart.maps = stroke.mapsBefore
            scheduleEditorRedraw()
        }
        finishStroke()
    default:
        break
    }
    return .undefined
}

func dropMapStroke() {
    if let stroke, stroke.tool.changesMap {
        recordMapEdit("\(stroke.layer.rawValue) stroke", before: stroke.mapsBefore)
    }
    stroke = nil
}

private func finishStroke() {
    if let stroke, !stroke.tool.changesMap {
        mapSelection.tool = .pencil
        scheduleEditorRedraw()
    }
    dropMapStroke()
}

private func strokePositions(_ positions: JSValue) -> [(x: Int, y: Int)]? {
    guard let array = positions.object.flatMap(JSArray.init) else { return nil }
    let numbers = array.map { $0.number.flatMap { Int(exactly: $0) } }
    guard numbers.count % 2 == 0, !numbers.contains(nil) else { return nil }
    return stride(from: 0, to: numbers.count, by: 2).map { i in (numbers[i]!, numbers[i + 1]!) }
}

private func continueStroke(to positions: [(x: Int, y: Int)]) {
    guard var current = stroke, let layout = shownMapLayout else { return }
    let selectionBefore = mapSelection
    var map = cart.tilemap(of: current.layer)
    let mapBefore = map
    for position in positions {
        let cell = mapSelection.cell(atX: position.x, y: position.y, in: layout)
        mapSelection.apply(current.tool, from: current.lastCell, to: cell, on: &map, shownIn: layout)
        current.lastCell = cell
    }
    stroke = current
    cart.setTilemap(map, of: current.layer)
    if map != mapBefore || mapSelection != selectionBefore {
        scheduleEditorRedraw()
    }
}
