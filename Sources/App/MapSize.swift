import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let widthGroup = document.getElementById("map-width")
nonisolated(unsafe) private let heightGroup = document.getElementById("map-height")

private func side(clickedIn event: JSValue) -> Int? {
    guard mapSelection.layer != .window,
        let button = event.target.closest("[data-side]").object,
        let side = string(from: button.dataset.side).flatMap({ Int($0) }),
        Tilemap.sides.contains(side)
    else {
        return nil
    }
    return side
}

nonisolated(unsafe) private let widthClicked = JSClosure { arguments in
    if let side = side(clickedIn: arguments[0]) {
        let layer = mapSelection.layer
        afterEarlierStorageWork { await resize(layer, columns: side, rows: nil) }
    }
    return .undefined
}

nonisolated(unsafe) private let heightClicked = JSClosure { arguments in
    if let side = side(clickedIn: arguments[0]) {
        let layer = mapSelection.layer
        afterEarlierStorageWork { await resize(layer, columns: nil, rows: side) }
    }
    return .undefined
}

private func resize(_ layer: MapLayer, columns: Int?, rows: Int?) async {
    guard shownView == .map else { return }
    dropMapStroke()
    let map = cart.tilemap(of: layer)
    let newColumns = columns ?? map.columns
    let newRows = rows ?? map.rows
    guard newColumns != map.columns || newRows != map.rows,
        let resized = map.resized(columns: newColumns, rows: newRows)
    else {
        return
    }
    if newColumns < map.columns || newRows < map.rows {
        let question = "Cut the \(layer.rawValue) layer to \(newColumns) by \(newRows)? Cells outside it are removed. Undo puts them back."
        guard await ask(question, confirm: "Cut", destructive: true) != nil else { return }
    }
    let mapsBefore = cart.maps
    cart.setTilemap(resized, of: layer)
    recordMapEdit("\(layer.rawValue) resize", before: mapsBefore)
    redrawMapView()
}

func startMapSize() {
    _ = widthGroup.addEventListener("click", widthClicked)
    _ = heightGroup.addEventListener("click", heightClicked)
}

func redrawSizeKeys(map: Tilemap) {
    let isDisabled = mapSelection.layer == .window ? "true" : "false"
    for side in Tilemap.sides {
        let widthKey = widthGroup.querySelector("[data-side='\(side)']")
        let heightKey = heightGroup.querySelector("[data-side='\(side)']")
        setPressed(widthKey, side == map.columns)
        setPressed(heightKey, side == map.rows)
        _ = widthKey.setAttribute("aria-disabled", isDisabled)
        _ = heightKey.setAttribute("aria-disabled", isDisabled)
    }
}
