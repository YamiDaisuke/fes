import Console
import Editors
import Testing

private var landscapeAtZoom2: MapAreaLayout { MapAreaLayout(zoom: 2, fittingWidth: 498, height: 660) }

@Test func viewStopsAtTheMapsRightAndBottomEdges() {
    var selection = MapSelection()
    selection.origin = MapCell(column: 40, row: 40)
    selection.keepInside(Tilemap(), layout: landscapeAtZoom2)
    #expect(selection.origin == MapCell(column: 3, row: 0))
}

@Test func viewOverASmallerMapStaysAtZero() {
    var selection = MapSelection()
    selection.origin = MapCell(column: 2, row: 5)
    selection.keepInside(Tilemap(), layout: MapAreaLayout(zoom: 2, fittingWidth: 826, height: 638))
    #expect(selection.origin == MapCell(column: 0, row: 0))
}

@Test func switchingToASmallerLayerPullsCursorAndViewInside() {
    let back = Tilemap(columns: 64, rows: 32)!
    let front = Tilemap()
    var selection = MapSelection()
    selection.cursor = MapCell(column: 50, row: 10)
    selection.scrollToCursor(in: landscapeAtZoom2)
    selection.keepInside(back, layout: landscapeAtZoom2)
    #expect(selection.origin == MapCell(column: 22, row: 0))

    selection.keepInside(front, layout: landscapeAtZoom2)
    #expect(selection.cursor == MapCell(column: 31, row: 10))
    #expect(selection.origin == MapCell(column: 3, row: 0))
}

@Test func scrollToCursorMovesTheLeastThatShowsIt() {
    let fiveByFour = MapAreaLayout(zoom: 2, fittingWidth: 86, height: 69)
    var selection = MapSelection()
    selection.origin = MapCell(column: 10, row: 10)

    selection.cursor = MapCell(column: 20, row: 12)
    selection.scrollToCursor(in: fiveByFour)
    #expect(selection.origin == MapCell(column: 16, row: 10))

    selection.cursor = MapCell(column: 3, row: 4)
    selection.scrollToCursor(in: fiveByFour)
    #expect(selection.origin == MapCell(column: 3, row: 4))

    selection.cursor = MapCell(column: 5, row: 6)
    selection.scrollToCursor(in: fiveByFour)
    #expect(selection.origin == MapCell(column: 3, row: 4))
}
