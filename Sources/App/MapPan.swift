import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private var grabbedCell: MapCell?

nonisolated(unsafe) let mapPanned = JSClosure { arguments in
    switch string(from: arguments[0]) {
    case "start":
        if shownView == .map, let layout = shownMapLayout, let position = lastPosition(in: arguments[1]) {
            leaveCellControls()
            let origin = mapSelection.origin
            grabbedCell = MapCell(column: origin.column + layout.cell(at: position.x), row: origin.row + layout.cell(at: position.y))
        }
    case "move":
        if let grabbedCell, let layout = shownMapLayout, let position = lastPosition(in: arguments[1]) {
            let originBefore = mapSelection.origin
            mapSelection.origin = panOrigin(grabbing: grabbedCell, atX: position.x, y: position.y, in: layout)
            mapSelection.keepInside(cart.tilemap(of: mapSelection.layer), layout: layout)
            if mapSelection.origin != originBefore {
                redrawMapView()
            }
        }
    case "end", "cancel":
        grabbedCell = nil
    default:
        break
    }
    return .undefined
}

private func lastPosition(in positions: JSValue) -> (x: Int, y: Int)? {
    guard let array = positions.object.flatMap(JSArray.init) else { return nil }
    let numbers = array.map { $0.number.flatMap { Int(exactly: $0) } }
    guard numbers.count >= 2, numbers.count % 2 == 0, !numbers.contains(nil) else { return nil }
    return (numbers[numbers.count - 2]!, numbers[numbers.count - 1]!)
}
