import Console
import Editors
import Storage
import Testing

private func art(_ step: Int) -> CartArt {
    var cart = Cart(name: "", mainLua: "")
    cart.mainPalette[0] = Color(red: UInt8(step % 256), green: UInt8(step / 256), blue: 0)
    return cart.art
}

@Test func undoingRestoresStepsNewestFirstAndRedoReplaysThemInOrder() {
    var history = EditHistory<CartArt>()
    history.record("stroke", before: art(0), after: art(1))
    history.record("fill", before: art(1), after: art(2))

    let undoneFill = history.undo(current: art(2))
    #expect(undoneFill?.edit == "fill")
    #expect(undoneFill?.snapshot == art(1))
    let undoneStroke = history.undo(current: art(1))
    #expect(undoneStroke?.edit == "stroke")
    #expect(undoneStroke?.snapshot == art(0))

    let redoneStroke = history.redo(current: art(0))
    #expect(redoneStroke?.edit == "stroke")
    #expect(redoneStroke?.snapshot == art(1))
    let redoneFill = history.redo(current: art(1))
    #expect(redoneFill?.edit == "fill")
    #expect(redoneFill?.snapshot == art(2))
    #expect(history.nextRedo == nil)
    #expect(history.nextUndo == "fill")
}

@Test func aNewEditAfterUndoDropsTheRedoSteps() {
    var history = EditHistory<CartArt>()
    history.record("stroke", before: art(0), after: art(1))
    _ = history.undo(current: art(1))
    history.record("paste", before: art(0), after: art(2))

    #expect(history.nextRedo == nil)
    #expect(history.redo(current: art(2)) == nil)
    #expect(history.undo(current: art(2))?.snapshot == art(0))
}

@Test func anEditThatChangesNothingRecordsNoStep() {
    var history = EditHistory<CartArt>()
    history.record("stroke", before: art(0), after: art(1))
    _ = history.undo(current: art(1))
    history.record("horizontal flip", before: art(0), after: art(0))

    #expect(history.nextUndo == nil)
    #expect(history.nextRedo == "stroke")
}

@Test func theStepPastTheLimitDropsTheOldest() {
    var history = EditHistory<CartArt>()
    for step in 0...EditHistory<CartArt>.stepLimit {
        history.record("stroke", before: art(step), after: art(step + 1))
    }
    var undone: CartArt?
    for _ in 0..<EditHistory<CartArt>.stepLimit {
        undone = history.undo(current: art(0))?.snapshot
    }

    #expect(undone == art(1))
    #expect(history.undo(current: art(0)) == nil)
}

@Test func mergingValuesOfTheSameEditMakeOneStepUntilMergingStops() {
    var history = EditHistory<CartArt>()
    history.record("main color 3", before: art(0), after: art(1), merging: true)
    history.record("main color 3", before: art(1), after: art(2), merging: true)
    #expect(history.undo(current: art(2))?.snapshot == art(0))
    #expect(history.nextUndo == nil)

    _ = history.redo(current: art(0))
    history.record("main color 3", before: art(2), after: art(3), merging: true)
    #expect(history.undo(current: art(3))?.snapshot == art(2))
    _ = history.redo(current: art(2))

    history.stopMerging()
    history.record("main color 3", before: art(3), after: art(4), merging: true)
    history.record("palette color", before: art(4), after: art(5))
    history.record("main color 3", before: art(5), after: art(6), merging: true)
    history.record("main color 4", before: art(6), after: art(7), merging: true)
    #expect(history.undo(current: art(7))?.snapshot == art(6))
    #expect(history.undo(current: art(6))?.snapshot == art(5))
    #expect(history.undo(current: art(5))?.snapshot == art(4))
    #expect(history.undo(current: art(4))?.snapshot == art(3))
}

@Test func stopMergingMakesTheNextValueANewStep() {
    var history = EditHistory<CartArt>()
    history.record("main color 3", before: art(3), after: art(4), merging: true)
    history.stopMerging()
    history.record("main color 3", before: art(4), after: art(5), merging: true)

    #expect(history.undo(current: art(5))?.snapshot == art(4))
    #expect(history.undo(current: art(4))?.snapshot == art(3))
}

@Test func undoStopsMergingSoTheNextValueDropsTheRedoSteps() {
    var history = EditHistory<CartArt>()
    history.record("main color 3", before: art(0), after: art(1), merging: true)
    history.stopMerging()
    history.record("main color 3", before: art(1), after: art(2), merging: true)
    _ = history.undo(current: art(2))
    history.record("main color 3", before: art(1), after: art(3), merging: true)

    #expect(history.nextRedo == nil)
    #expect(history.undo(current: art(3))?.snapshot == art(1))
    #expect(history.undo(current: art(1))?.snapshot == art(0))
}

@Test func aPickerSessionEndingOnItsStartingColorLeavesNoStep() {
    var history = EditHistory<CartArt>()
    history.record("main color 3", before: art(0), after: art(1), merging: true)
    history.stopMerging()
    history.record("main color 3", before: art(1), after: art(2), merging: true)
    history.record("main color 3", before: art(2), after: art(1), merging: true)
    #expect(history.nextUndo == "main color 3")
    history.record("main color 3", before: art(1), after: art(3), merging: true)

    #expect(history.undo(current: art(3))?.snapshot == art(1))
    #expect(history.undo(current: art(1))?.snapshot == art(0))
    #expect(history.nextUndo == nil)
}

@Test func undoAndRedoOnAnEmptyHistoryReturnNothing() {
    var history = EditHistory<CartArt>()
    #expect(history.undo(current: art(0)) == nil)
    #expect(history.redo(current: art(0)) == nil)
}

@Test func undoingAMapStepBringsBackTheLayerItChangedAndRepaintingTheSameCellRecordsNothing() {
    var cart = Cart(name: "", mainLua: "")
    cart.frontMap[column: 0, row: 0] = Tilemap.Cell(tile: 5, palette: 1)
    cart.windowMap[column: 0, row: 0] = Tilemap.Cell(tile: 6, palette: 2)
    let before = cart.maps
    cart.backMap[column: 3, row: 2] = Tilemap.Cell(tile: 17, palette: 1)
    let painted = cart.maps
    var history = EditHistory<CartMaps>()
    history.record("back cell", before: before, after: painted)

    var restored = Cart(name: "", mainLua: "")
    restored.maps = history.undo(current: painted)!.snapshot
    #expect(restored.backMap[column: 3, row: 2] == Tilemap.Cell(tile: 0, palette: 0))
    #expect(restored.frontMap[column: 0, row: 0] == Tilemap.Cell(tile: 5, palette: 1))
    #expect(restored.windowMap[column: 0, row: 0] == Tilemap.Cell(tile: 6, palette: 2))
    #expect(history.redo(current: restored.maps)?.snapshot == painted)

    cart.backMap[column: 3, row: 2] = Tilemap.Cell(tile: 17, palette: 1)
    history.record("back cell", before: painted, after: cart.maps)
    #expect(history.undo(current: cart.maps)?.snapshot == before)
    #expect(history.nextUndo == nil)
}

@Test func undoingAKindChangeBringsBackTheTonesItMergedWithTheWaveShapesAndMusic() {
    var cart = Cart(name: "", mainLua: "")
    cart.soundEffects[4].kind = .wave
    for tone in 0...7 { cart.soundEffects[4].steps[tone].tone = UInt8(tone) }
    cart.waveShapes[3] = WaveShape.defaults[0]
    cart.musicPatterns[9].soundEffectNumbers[0] = 0
    let before = cart.sounds
    cart.soundEffects[4].changeKind(to: .pulse)
    var history = EditHistory<CartSounds>()
    history.record("sfx 4 kind", before: before, after: cart.sounds)

    var restored = Cart(name: "", mainLua: "")
    restored.sounds = history.undo(current: cart.sounds)!.snapshot
    #expect(restored.soundEffects[4].steps.prefix(8).map(\.tone) == Array(0...7))
    #expect(restored.sounds == before)
}
