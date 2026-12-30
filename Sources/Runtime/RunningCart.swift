import CLua
import Console
import Synth

private let messageHandlerIndex: Int32 = 1
private let globalsIndex: Int32 = 2

public final class RunningCart {
    public private(set) var error: String?
    public internal(set) var ppu: PPU
    public private(set) var apuRegisters = APURegisters()
    var apu: APU
    var nextSpriteSlot = 0
    var cameraX = 0
    var cameraY = 0
    private(set) var input = Input()
    private let meter = UnsafeMutablePointer<BudgetMeter>.allocate(capacity: 1)
    let modules: [String: String]
    private let state: OpaquePointer

    public init(mainLua: String, modules: [String: String] = [:], ppu: PPU = PPU(), apu: APU = APU()) {
        self.ppu = ppu
        self.apu = apu
        self.modules = modules
        meter.initialize(to: BudgetMeter())
        state = newStateWithinBudget(meter: meter)
        openSandbox(state)
        registerConsoleAPI(state, cart: self)
        registerRequire(state, cart: self)
        lua_pushcclosure(state, appendTraceback, 0)
        lua_getglobal(state, "_G")

        meter.pointee.startPeriod()
        startEnforcingCPUBudget(state)
        let loadStatus = loadCode(state, mainLua, fileName: "main.lua", meter: meter)
        guard loadStatus == LUA_OK else {
            stop(status: loadStatus)
            return
        }
        callFunctionOnTop()
        callGlobal("_init")
    }

    deinit {
        lua_close(state)
        meter.deallocate()
    }

    public func runFrame(input: Input) {
        self.input = input
        meter.pointee.startPeriod()
        callGlobal("_update")
        callGlobal("_draw")
        apuRegisters = error == nil ? apu.tick() : APURegisters()
    }

    private func callGlobal(_ name: String) {
        guard error == nil else { return }
        lua_pushstring(state, name)
        lua_rawget(state, globalsIndex)
        if lua_type(state, -1) == LUA_TNIL {
            lua_settop(state, globalsIndex)
            return
        }
        callFunctionOnTop()
    }

    private func callFunctionOnTop() {
        meter.pointee.isMemoryCapped = true
        let status = lua_pcallk(state, 0, 0, messageHandlerIndex, 0, nil)
        meter.pointee.isMemoryCapped = false
        if status != LUA_OK {
            stop(status: status)
        } else if meter.pointee.instructionsLeft <= 0 {
            error = "CPU budget exceeded"
        }
    }

    private func stop(status: Int32) {
        error = errorText(state, status: status)
        lua_settop(state, globalsIndex)
    }
}

private func appendTraceback(_ state: OpaquePointer?) -> Int32 {
    let isStringOrNumber = lua_tolstring(state, 1, nil) != nil
    if !isStringOrNumber {
        let tostringGaveString = luaL_callmeta(state, 1, "__tostring") != 0 && lua_type(state, -1) == LUA_TSTRING
        if !tostringGaveString {
            let typeName = String(cString: lua_typename(state, lua_type(state, 1)))
            lua_pushstring(state, "(error object is a \(typeName) value)")
        }
    }
    lua_pushstring(state, "\n")
    luaL_traceback(state, state, nil, 1)
    lua_concat(state, 3)
    return 1
}
