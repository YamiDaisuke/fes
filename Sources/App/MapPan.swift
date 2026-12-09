import Editors

nonisolated(unsafe) private var grabbedCell: MapCell?

func grabMap(at position: (x: Int, y: Int), in layout: MapAreaLayout) {
    grabbedCell = mapSelection.cell(atX: position.x, y: position.y, in: layout)
}

func dragMap(to position: (x: Int, y: Int)) {
    guard let grabbedCell, let layout = shownMapLayout else { return }
    let originBefore = mapSelection.origin
    mapSelection.origin = panOrigin(grabbing: grabbedCell, atX: position.x, y: position.y, in: layout)
    mapSelection.keepInside(cart.tilemap(of: mapSelection.layer), layout: layout)
    if mapSelection.origin != originBefore {
        redrawMapView()
    }
}

func releaseMap() {
    grabbedCell = nil
}
