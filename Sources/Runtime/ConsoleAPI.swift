import CLua
import Console

// Read every argument, then fetch the cart; nothing after the fetch may raise: a Lua error longjmps past Swift releases (docs/decisions/011-console-api-v0.md).
func registerConsoleAPI(_ state: OpaquePointer, cart: RunningCart) {
    let bindings: [(String, lua_CFunction)] = [
        ("cls", cls),
        ("spr", spr),
        ("btn", btn),
        ("btnp", btnp),
        ("mset", mset),
        ("mget", mget),
        ("map", map),
        ("camera", camera),
        ("sfx", sfx),
        ("music", music),
    ]
    for (name, function) in bindings {
        lua_pushlightuserdata(state, Unmanaged.passUnretained(cart).toOpaque())
        lua_pushcclosure(state, function, 1)
        lua_setglobal(state, name)
    }
}

func runningCart(_ state: OpaquePointer?) -> RunningCart {
    Unmanaged<RunningCart>.fromOpaque(lua_touserdata(state, firstUpvalueIndex)!).takeUnretainedValue()
}

private func cls(_ state: OpaquePointer?) -> Int32 {
    let cart = runningCart(state)
    cart.ppu.sprites = SpriteTable()
    cart.nextSpriteSlot = 0
    return 0
}

private func spr(_ state: OpaquePointer?) -> Int32 {
    let tile = checkWrappedInteger(state, 1)
    let x = checkWrappedInteger(state, 2)
    let y = checkWrappedInteger(state, 3)
    let palette = optionalWrappedInteger(state, 4, default: 0)
    let isFlippedHorizontally = optionalBoolean(state, 5)
    let isFlippedVertically = optionalBoolean(state, 6)
    let isBehindBackground = optionalBoolean(state, 7)
    let cart = runningCart(state)
    guard cart.nextSpriteSlot < SpriteTable.count else { return 0 }
    cart.ppu.sprites[cart.nextSpriteSlot] = Sprite(
        x: x - cart.cameraX,
        y: y - cart.cameraY,
        tile: tile,
        palette: palette,
        isFlippedHorizontally: isFlippedHorizontally,
        isFlippedVertically: isFlippedVertically,
        isBehindBackground: isBehindBackground
    )
    cart.nextSpriteSlot += 1
    return 0
}

private func btn(_ state: OpaquePointer?) -> Int32 {
    let button = checkButton(state, 1)
    let cart = runningCart(state)
    let isHeld = button.map { cart.input.isHeld($0) } ?? false
    lua_pushboolean(state, isHeld ? 1 : 0)
    return 1
}

private func btnp(_ state: OpaquePointer?) -> Int32 {
    let button = checkButton(state, 1)
    let cart = runningCart(state)
    let wasPressed = button.map { cart.input.wasPressedThisFrame($0) } ?? false
    lua_pushboolean(state, wasPressed ? 1 : 0)
    return 1
}

private func mset(_ state: OpaquePointer?) -> Int32 {
    let column = checkWrappedInteger(state, 1)
    let row = checkWrappedInteger(state, 2)
    let tile = checkWrappedInteger(state, 3)
    let palette = optionalWrappedInteger(state, 4, default: 0)
    let isFlippedHorizontally = optionalBoolean(state, 5)
    let isFlippedVertically = optionalBoolean(state, 6)
    let layer = optionalLayer(state, 7)
    let cart = runningCart(state)
    let cell = Tilemap.Cell(
        tile: tile,
        palette: palette,
        isFlippedHorizontally: isFlippedHorizontally,
        isFlippedVertically: isFlippedVertically
    )
    switch layer {
    case .back: cart.ppu.back[column: column, row: row] = cell
    case .front: cart.ppu.front[column: column, row: row] = cell
    case .window: cart.ppu.window[column: column, row: row] = cell
    }
    return 0
}

private func mget(_ state: OpaquePointer?) -> Int32 {
    let column = checkWrappedInteger(state, 1)
    let row = checkWrappedInteger(state, 2)
    let layer = optionalLayer(state, 3)
    let cart = runningCart(state)
    let cell = switch layer {
    case .back: cart.ppu.back[column: column, row: row]
    case .front: cart.ppu.front[column: column, row: row]
    case .window: cart.ppu.window[column: column, row: row]
    }
    lua_pushinteger(state, lua_Integer(cell.tile))
    lua_pushinteger(state, lua_Integer(cell.palette))
    lua_pushboolean(state, cell.isFlippedHorizontally ? 1 : 0)
    lua_pushboolean(state, cell.isFlippedVertically ? 1 : 0)
    return 4
}

private func map(_ state: OpaquePointer?) -> Int32 {
    let layer = checkLayer(state, 1)
    let x = optionalWrappedInteger(state, 2, default: 0)
    let y = optionalWrappedInteger(state, 3, default: 0)
    let cart = runningCart(state)
    switch layer {
    case .back:
        cart.ppu.backScrollX = x
        cart.ppu.backScrollY = y
    case .front:
        cart.ppu.frontScrollX = x
        cart.ppu.frontScrollY = y
    case .window:
        cart.ppu.windowX = x
        cart.ppu.windowY = y
    }
    return 0
}

private func camera(_ state: OpaquePointer?) -> Int32 {
    let x = optionalWrappedInteger(state, 1, default: 0)
    let y = optionalWrappedInteger(state, 2, default: 0)
    let cart = runningCart(state)
    cart.cameraX = x
    cart.cameraY = y
    cart.ppu.backScrollX = x
    cart.ppu.backScrollY = y
    cart.ppu.frontScrollX = x
    cart.ppu.frontScrollY = y
    return 0
}

private let numberThatStops = -1

private func sfx(_ state: OpaquePointer?) -> Int32 {
    let soundEffect = checkSoundEffect(state, 1)
    let channel = optionalChannel(state, 2)
    if let channel, soundEffect != numberThatStops {
        checkKind(state, ofSoundEffect: soundEffect, fitsChannel: channel)
    }
    let cart = runningCart(state)
    switch (soundEffect, channel) {
    case (numberThatStops, let channel?): cart.apu.stop(channel: channel)
    case (numberThatStops, nil): APU.channelKinds.indices.forEach { cart.apu.stop(channel: $0) }
    case (_, let channel?): cart.apu.play(soundEffect: soundEffect, on: channel)
    case (_, nil): cart.apu.play(soundEffect: soundEffect)
    }
    return 0
}

private func music(_ state: OpaquePointer?) -> Int32 {
    let pattern = checkPattern(state, 1)
    let cart = runningCart(state)
    if pattern == numberThatStops {
        cart.apu.stopMusic()
    } else {
        cart.apu.startMusic(at: pattern)
    }
    return 0
}

private func checkFiniteNumber(_ state: OpaquePointer?, _ index: Int32) -> Double {
    let number = luaL_checknumber(state, index)
    guard number.isFinite else {
        // luaL_argerror longjmps to the cart's lua_pcall, so the return below never runs.
        luaL_argerror(state, index, cString("finite number expected"))
        return 0
    }
    return number
}

private func checkFlooredNumber(_ state: OpaquePointer?, _ index: Int32) -> Double {
    checkFiniteNumber(state, index).rounded(.down)
}

private func checkWrappedInteger(_ state: OpaquePointer?, _ index: Int32) -> Int {
    // 65536 is a multiple of every field width and keeps Int(...) in range on 32-bit wasm: decision 011.
    Int(checkFlooredNumber(state, index).truncatingRemainder(dividingBy: 65536))
}

private func optionalWrappedInteger(_ state: OpaquePointer?, _ index: Int32, default defaultValue: Int) -> Int {
    isAbsent(state, index) ? defaultValue : checkWrappedInteger(state, index)
}

private func optionalBoolean(_ state: OpaquePointer?, _ index: Int32) -> Bool {
    if isAbsent(state, index) { return false }
    luaL_checktype(state, index, LUA_TBOOLEAN)
    return lua_toboolean(state, index) != 0
}

private func checkButton(_ state: OpaquePointer?, _ index: Int32) -> Button? {
    Int(exactly: luaL_checknumber(state, index).rounded(.down)).flatMap { Button(rawValue: $0) }
}

private enum Layer: Int {
    case back, front, window
}

private func checkLayer(_ state: OpaquePointer?, _ index: Int32) -> Layer {
    Layer(rawValue: checkInteger(state, index, in: 0..<3, orRaise: cString("layer 0, 1 or 2 expected")))!
}

private func optionalLayer(_ state: OpaquePointer?, _ index: Int32) -> Layer {
    isAbsent(state, index) ? .back : checkLayer(state, index)
}

private func checkSoundEffect(_ state: OpaquePointer?, _ index: Int32) -> Int {
    checkInteger(
        state, index, in: numberThatStops..<APU.soundEffectCount,
        orRaise: cString("sound effect 0 to 63 expected, or -1 to stop"))
}

private func checkPattern(_ state: OpaquePointer?, _ index: Int32) -> Int {
    checkInteger(
        state, index, in: numberThatStops..<APU.musicPatternCount,
        orRaise: cString("pattern 0 to 63 expected, or -1 to stop"))
}

private func optionalChannel(_ state: OpaquePointer?, _ index: Int32) -> Int? {
    if isAbsent(state, index) { return nil }
    return checkInteger(state, index, in: APU.channelKinds.indices, orRaise: cString("channel 0, 1, 2 or 3 expected"))
}

private func checkInteger(
    _ state: OpaquePointer?, _ index: Int32, in allowed: Range<Int>, orRaise message: UnsafePointer<CChar>
) -> Int {
    let number = checkFiniteNumber(state, index)
    guard let integer = Int(exactly: number), allowed.contains(integer) else {
        luaL_argerror(state, index, message)
        return 0
    }
    return integer
}

private func checkKind(_ state: OpaquePointer?, ofSoundEffect soundEffect: Int, fitsChannel channel: Int) {
    let kind = kindOfSoundEffect(state, soundEffect)
    let channelKind = APU.channelKinds[channel]
    guard kind != channelKind else { return }
    lua_pushstring(state, cString("channel "))
    lua_pushinteger(state, lua_Integer(channel))
    lua_pushstring(state, cString(channelKind == .pulse ? " is a " : " is the "))
    lua_pushstring(state, name(of: channelKind))
    lua_pushstring(state, cString(" channel; sfx "))
    lua_pushinteger(state, lua_Integer(soundEffect))
    lua_pushstring(state, cString(" is "))
    lua_pushstring(state, name(of: kind))
    lua_concat(state, 8)
    luaL_argerror(state, 2, lua_tolstring(state, -1, nil))
}

// Fetches the cart in its own frame, so nothing is left to release when checkKind raises.
private func kindOfSoundEffect(_ state: OpaquePointer?, _ soundEffect: Int) -> ChannelKind {
    runningCart(state).apu.soundEffects[soundEffect].kind
}

private func name(of kind: ChannelKind) -> UnsafePointer<CChar> {
    switch kind {
    case .pulse: cString("pulse")
    case .wave: cString("wave")
    case .noise: cString("noise")
    }
}

// An implicit String-to-C conversion allocates at -Onone, and the longjmp skips its release.
func cString(_ text: StaticString) -> UnsafePointer<CChar> {
    UnsafeRawPointer(text.utf8Start).assumingMemoryBound(to: CChar.self)
}

private func isAbsent(_ state: OpaquePointer?, _ index: Int32) -> Bool {
    lua_type(state, index) <= LUA_TNIL
}
