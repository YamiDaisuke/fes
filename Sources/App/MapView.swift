import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let document = JSObject.global.document
nonisolated(unsafe) private let artView = JSObject.global.fesArtView
nonisolated(unsafe) private let sheetArea = document.getElementById("map-sheet-area")
nonisolated(unsafe) private let mapArea = document.getElementById("map-area")
nonisolated(unsafe) private let sheetCanvas = document.getElementById("map-sheet")
nonisolated(unsafe) private let mapCanvas = document.getElementById("map-canvas")
nonisolated(unsafe) private let toolGroup = document.getElementById("map-tool")
nonisolated(unsafe) private let flipHorizontallyKey = document.getElementById("map-flip-horizontal")
nonisolated(unsafe) private let flipVerticallyKey = document.getElementById("map-flip-vertical")
nonisolated(unsafe) private let paletteGroup = document.getElementById("map-palette")
nonisolated(unsafe) private let layerGroup = document.getElementById("map-layer")
nonisolated(unsafe) private let layersKey = document.getElementById("map-layers")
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

nonisolated(unsafe) private let toolClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-tool]").object,
       let tool = string(from: button.dataset.tool).flatMap(MapTool.init(rawValue:)) {
        mapSelection.tool = tool
        redrawMapView()
    }
    return .undefined
}

nonisolated(unsafe) private let flipHorizontallyClicked = JSClosure { _ in
    mapSelection.brush.isFlippedHorizontally.toggle()
    redrawMapView()
    return .undefined
}

nonisolated(unsafe) private let flipVerticallyClicked = JSClosure { _ in
    mapSelection.brush.isFlippedVertically.toggle()
    redrawMapView()
    return .undefined
}

nonisolated(unsafe) private let paletteClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-palette]").object,
       let palette = string(from: button.dataset.palette).flatMap({ Int($0) }),
       (0..<PaletteBank.paletteCount).contains(palette) {
        mapSelection.brush.palette = palette
        redrawMapView()
    }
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

nonisolated(unsafe) private let layersClicked = JSClosure { _ in
    guard mapSelection.layer != .back else { return .undefined }
    mapSelection.showsLayersBeneath.toggle()
    redrawMapView()
    return .undefined
}

nonisolated(unsafe) private let zoomClicked = JSClosure { arguments in
    if let button = arguments[0].target.closest("[data-zoom]").object,
       let zoom = string(from: button.dataset.zoom).flatMap({ Int($0) }),
       MapAreaLayout.zooms.contains(zoom) {
        dropMapStroke()
        mapSelection.zoom = zoom
        redrawMapView()
    }
    return .undefined
}

nonisolated(unsafe) private let tileChanged = JSClosure { _ in
    if let tile = string(from: tileSlider.value).flatMap({ Int($0) }), (0..<TileBank.tileCount).contains(tile) {
        mapSelection.brush.tile = tile
        redrawMapView()
    }
    return .undefined
}

nonisolated(unsafe) private let sheetTapped = JSClosure { arguments in
    if let layout = shownSheetLayout,
       let x = arguments[0].number.flatMap({ Int(exactly: $0) }),
       let y = arguments[1].number.flatMap({ Int(exactly: $0) }),
       let tile = sheetTile(atX: x, y: y, in: layout) {
        mapSelection.brush.tile = tile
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
    _ = toolGroup.addEventListener("click", toolClicked)
    _ = flipHorizontallyKey.addEventListener("click", flipHorizontallyClicked)
    _ = flipVerticallyKey.addEventListener("click", flipVerticallyClicked)
    _ = paletteGroup.addEventListener("click", paletteClicked)
    _ = layerGroup.addEventListener("click", layerClicked)
    _ = layersKey.addEventListener("click", layersClicked)
    _ = zoomGroup.addEventListener("click", zoomClicked)
    _ = tileSlider.addEventListener("input", tileChanged)
    _ = artView.onTap(sheetCanvas, sheetTapped)
    _ = artView.onStroke(mapCanvas, mapStroked)
    startCellControls()
    startMapUndo()
    startMapSize()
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
    let tile = mapSelection.brush.tile
    let colors = cart.previewColors(bank: .background, palette: mapSelection.brush.palette)
    let block = TileBlock(selectedTile: tile, size: .one)
    blit(tileSheetImage(tiles: cart.backgroundTiles, colors: colors, block: block, layout: sheetLayout), into: sheetCanvas)
    let map = cart.tilemap(of: mapSelection.layer)
    mapSelection.keepInside(map, layout: mapLayout)
    let cursor = isCellCursorShown ? mapSelection.cursor : nil
    blit(mapAreaImage(of: cart, selection: mapSelection, cursor: cursor, layout: mapLayout), into: mapCanvas)
    shownSheetLayout = sheetLayout
    shownMapLayout = mapLayout

    for tool in MapTool.allCases {
        setPressed(toolGroup.querySelector("[data-tool='\(tool.rawValue)']"), tool == mapSelection.tool)
    }
    setPressed(flipHorizontallyKey, mapSelection.brush.isFlippedHorizontally)
    setPressed(flipVerticallyKey, mapSelection.brush.isFlippedVertically)
    for palette in 0..<PaletteBank.paletteCount {
        setPressed(paletteGroup.querySelector("[data-palette='\(palette)']"), palette == mapSelection.brush.palette)
    }
    for layer in MapLayer.allCases {
        setPressed(layerGroup.querySelector("[data-layer='\(layer.rawValue)']"), layer == mapSelection.layer)
    }
    setPressed(layersKey, mapSelection.showsLayersBeneath)
    _ = layersKey.setAttribute("aria-disabled", mapSelection.layer == .back ? "true" : "false")
    for zoom in MapAreaLayout.zooms {
        setPressed(zoomGroup.querySelector("[data-zoom='\(zoom)']"), zoom == mapSelection.zoom)
    }
    tileSlider.value = .string(String(tile))
    _ = tileSlider.setAttribute("aria-valuetext", "\(tile), column \(tile % sheetColumns), row \(tile / sheetColumns)")
    tileNumber.textContent = .string(String(tile))
    redrawCellControls(map: map)
    redrawSizeKeys(map: map)
    redrawMapUndoButtons()
}
