import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let artView = JSObject.global.fesArtView
nonisolated(unsafe) private let sheetArea = document.getElementById("map-sheet-area")
nonisolated(unsafe) private let mapArea = document.getElementById("map-area")
nonisolated(unsafe) private let sheetCanvas = document.getElementById("map-sheet")
nonisolated(unsafe) private let mapCanvas = document.getElementById("map-canvas")
nonisolated(unsafe) private let layerGroup = document.getElementById("map-layer")
nonisolated(unsafe) private let zoomGroup = document.getElementById("map-zoom")
nonisolated(unsafe) private let tileSlider = document.getElementById("map-tile")
nonisolated(unsafe) private let tileNumber = document.getElementById("map-tile-number")

nonisolated(unsafe) var mapSelection = MapSelection()
nonisolated(unsafe) private var shownSheetLayout: GridLayout?
nonisolated(unsafe) var shownMapLayout: MapAreaLayout?

nonisolated(unsafe) private let mapClicked = JSClosure { _ in
    show(.map)
    redrawMapView()
    _ = tileSlider.focus()
    return .undefined
}

nonisolated(unsafe) private let layerClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-layer]").object,
       let layer = string(from: button.dataset.layer).flatMap(MapLayer.init(rawValue:)) {
        mapSelection.layer = layer
        redrawMapView()
    }
    return .undefined
}

nonisolated(unsafe) private let zoomClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-zoom]").object,
       let zoom = string(from: button.dataset.zoom).flatMap({ Int($0) }),
       MapAreaLayout.zooms.contains(zoom) {
        mapSelection.zoom = zoom
        redrawMapView()
    }
    return .undefined
}

nonisolated(unsafe) private let tileChanged = JSClosure { _ in
    if let tile = string(from: tileSlider.value).flatMap({ Int($0) }), (0..<TileBank.tileCount).contains(tile) {
        mapSelection.tile = tile
        redrawMapView()
    }
    return .undefined
}

nonisolated(unsafe) private let sheetTapped = JSClosure { arguments in
    if let layout = shownSheetLayout,
       let x = arguments[0].number.flatMap({ Int(exactly: $0) }),
       let y = arguments[1].number.flatMap({ Int(exactly: $0) }),
       let tile = sheetTile(atX: x, y: y, in: layout) {
        mapSelection.tile = tile
        redrawMapView()
    }
    return .undefined
}

nonisolated(unsafe) private let mapResized = JSClosure { _ in
    redrawMapView()
    return .undefined
}

func startMapView() {
    _ = document.getElementById("show-map").addEventListener("click", mapClicked)
    _ = layerGroup.addEventListener("click", layerClicked)
    _ = zoomGroup.addEventListener("click", zoomClicked)
    _ = tileSlider.addEventListener("input", tileChanged)
    _ = artView.onTap(sheetCanvas, sheetTapped)
    _ = artView.onStroke(mapCanvas, mapPanned)
    startCellControls()
    let resizeObserver = JSObject.global.ResizeObserver.function!.new(mapResized)
    _ = resizeObserver.observe!(sheetArea)
    _ = resizeObserver.observe!(mapArea)
}

func redrawMapView() {
    guard shownView == .map else { return }
    let sheetBox = flooredSize(of: sheetArea)
    let mapBox = flooredSize(of: mapArea)
    let sheetLayout = tileSheetLayout(fittingWidth: sheetBox.width, height: sheetBox.height)
    let mapLayout = MapAreaLayout(zoom: mapSelection.zoom, fittingWidth: mapBox.width, height: mapBox.height)
    let tile = mapSelection.tile
    let colors = cart.previewColors(bank: .background, palette: 0)
    let block = TileBlock(selectedTile: tile, size: .one)
    blit(tileSheetImage(tiles: cart.backgroundTiles, colors: colors, block: block, layout: sheetLayout), into: sheetCanvas)
    let map = cart.tilemap(of: mapSelection.layer)
    mapSelection.keepInside(map, layout: mapLayout)
    let cursor = isCellCursorShown ? mapSelection.cursor : nil
    blit(mapAreaImage(of: cart, selection: mapSelection, cursor: cursor, layout: mapLayout), into: mapCanvas)
    shownSheetLayout = sheetLayout
    shownMapLayout = mapLayout

    for layer in MapLayer.allCases {
        setPressed(layerGroup.querySelector("[data-layer='\(layer.rawValue)']"), layer == mapSelection.layer)
    }
    for zoom in MapAreaLayout.zooms {
        setPressed(zoomGroup.querySelector("[data-zoom='\(zoom)']"), zoom == mapSelection.zoom)
    }
    tileSlider.value = .string(String(tile))
    _ = tileSlider.setAttribute("aria-valuetext", "\(tile), column \(tile % sheetColumns), row \(tile / sheetColumns)")
    tileNumber.textContent = .string(String(tile))
    redrawCellControls(map: map)
}
