import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let cellGroup = document.getElementById("map-cell")
nonisolated(unsafe) private let columnSlider = document.getElementById("map-cell-column")
nonisolated(unsafe) private let rowSlider = document.getElementById("map-cell-row")
nonisolated(unsafe) private let applyButton = document.getElementById("map-cell-apply")

nonisolated(unsafe) var isCellCursorShown = false

nonisolated(unsafe) private let cursorMoved = JSClosure { _ in
    let map = cart.tilemap(of: mapSelection.layer)
    if let column = cellNumber(in: columnSlider, below: map.columns), let row = cellNumber(in: rowSlider, below: map.rows) {
        mapSelection.cursor = MapCell(column: column, row: row)
        if let layout = shownMapLayout {
            mapSelection.scrollToCursor(in: layout)
        }
        redrawMapView()
    }
    return .undefined
}

nonisolated(unsafe) private let applyClicked = JSClosure { _ in
    dropMapStroke()
    guard mapSelection.tool != .move, let layout = shownMapLayout else { return .undefined }
    mapSelection.scrollToCursor(in: layout)
    let cursor = mapSelection.cursor
    let mapsBefore = cart.maps
    var map = cart.tilemap(of: mapSelection.layer)
    mapSelection.apply(mapSelection.tool, from: cursor, to: cursor, on: &map, shownIn: layout)
    cart.setTilemap(map, of: mapSelection.layer)
    if mapSelection.tool.changesMap {
        recordMapEdit("\(mapSelection.layer.rawValue) cell", before: mapsBefore)
    } else {
        mapSelection.tool = .pencil
    }
    redrawMapView()
    return .undefined
}

nonisolated(unsafe) private let cellFocusIn = JSClosure { _ in
    isCellCursorShown = true
    redrawMapView()
    return .undefined
}

nonisolated(unsafe) private let cellFocusOut = JSClosure { arguments in
    if cellGroup.contains(arguments[0].relatedTarget).boolean != true {
        isCellCursorShown = false
        redrawMapView()
    }
    return .undefined
}

func startCellControls() {
    _ = columnSlider.addEventListener("input", cursorMoved)
    _ = rowSlider.addEventListener("input", cursorMoved)
    _ = applyButton.addEventListener("click", applyClicked)
    _ = cellGroup.addEventListener("focusin", cellFocusIn)
    _ = cellGroup.addEventListener("focusout", cellFocusOut)
}

func leaveCellControls() {
    if isCellCursorShown {
        _ = document.activeElement.blur()
    }
}

func redrawCellControls(map: Tilemap) {
    let cursor = mapSelection.cursor
    let tile = map[column: cursor.column, row: cursor.row].tile
    // The browser clamps value to the old max, so max goes first.
    _ = columnSlider.setAttribute("max", String(map.columns - 1))
    _ = rowSlider.setAttribute("max", String(map.rows - 1))
    columnSlider.value = .string(String(cursor.column))
    rowSlider.value = .string(String(cursor.row))
    _ = columnSlider.setAttribute("aria-valuetext", "\(cursor.column), tile \(tile)")
    _ = rowSlider.setAttribute("aria-valuetext", "\(cursor.row), tile \(tile)")
    let applyLabel = switch mapSelection.tool {
    case .move, .pencil: "Paint cell"
    case .picker: "Pick cell"
    case .eraser: "Erase cell"
    }
    // WebKit sends no click if the pressed text is replaced before mouseup, and the focusin redraw runs in between.
    if string(from: applyButton.textContent) != applyLabel {
        applyButton.textContent = .string(applyLabel)
    }
    _ = applyButton.setAttribute("aria-disabled", mapSelection.tool == .move ? "true" : "false")
}

private func cellNumber(in slider: JSValue, below count: Int) -> Int? {
    guard let number = string(from: slider.value).flatMap({ Int($0) }), (0..<count).contains(number) else {
        return nil
    }
    return number
}
