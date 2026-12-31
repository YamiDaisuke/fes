import Console
import Synth
import Testing

@testable import Runtime

private func apuWhereVolumeIsTheSoundEffectNumber() -> APU {
    var apu = APU()
    for (number, kind) in [(1, ChannelKind.pulse), (2, .wave), (3, .noise), (4, .pulse)] {
        apu.soundEffects[number].kind = kind
        apu.soundEffects[number].steps = Array(
            repeating: SoundEffect.Step(note: 45, volume: UInt8(number)), count: SoundEffect.stepCount)
    }
    apu.musicPatterns[5].soundEffectNumbers = [1, 4, 2, 3]
    return apu
}

private func soundCart(_ mainLua: String) -> RunningCart {
    RunningCart(mainLua: mainLua, apu: apuWhereVolumeIsTheSoundEffectNumber())
}

private func volumesAfterOneFrame(_ cart: RunningCart) -> [UInt8] {
    cart.runFrame(input: Input())
    return cart.apuRegisters.channels.map(\.volume)
}

@Test func sfxWithoutAChannelPlaysOnOneOfItsKind() {
    #expect(volumesAfterOneFrame(soundCart("sfx(1) sfx(2) sfx(3) sfx(4)")) == [1, 4, 2, 3])
}

@Test func sfxPlaysOnTheChannelItNames() {
    #expect(volumesAfterOneFrame(soundCart("sfx(1, 1)")) == [0, 1, 0, 0])
}

@Test func theLastSoundEffectAndTheLastPatternPlay() {
    var apu = APU()
    apu.soundEffects[63].steps[0].volume = 1
    #expect(volumesAfterOneFrame(RunningCart(mainLua: "sfx(63)", apu: apu)) == [1, 0, 0, 0])
    apu.musicPatterns[63].soundEffectNumbers[1] = 63
    #expect(volumesAfterOneFrame(RunningCart(mainLua: "music(63)", apu: apu)) == [0, 1, 0, 0])
}

@Test func sfxMinusOneStopsOneChannelOrAllAndLeavesMusic() {
    #expect(volumesAfterOneFrame(soundCart("sfx(1) sfx(2) sfx(3) sfx(-1, 0)")) == [0, 0, 2, 3])
    #expect(volumesAfterOneFrame(soundCart("sfx(1) sfx(2) sfx(3) sfx(4) sfx(-1)")) == [0, 0, 0, 0])
    #expect(volumesAfterOneFrame(soundCart("music(5) sfx(4, 0) sfx(-1)")) == [1, 4, 2, 3])
}

@Test func musicPlaysItsPatternAndMinusOneStopsItButNotSoundEffects() {
    #expect(volumesAfterOneFrame(soundCart("music(5)")) == [1, 4, 2, 3])
    #expect(volumesAfterOneFrame(soundCart("music(5) sfx(4, 0) music(-1)")) == [4, 0, 0, 0])
}

@Test func aSoundNumberOutOfRangeRaisesAtTheCartLine() {
    let cart = soundCart("""
        local function failure(call) local _, message = pcall(call) return message end
        error(table.concat({
          failure(function() sfx(64) end),
          failure(function() sfx(-2) end),
          failure(function() sfx(1.5) end),
          failure(function() sfx(1, 4) end),
          failure(function() sfx(-1, -1) end),
          failure(function() sfx(1, 2) end),
          failure(function() sfx(3, 0) end),
          failure(function() sfx(0/0) end),
          failure(function() sfx("a") end),
          failure(function() music(64) end),
          failure(function() music(1/0) end),
          failure(function() music() end),
        }, "|"), 0)
        """)
    #expect(firstErrorLine(cart)!.split(separator: "|") == [
        "main.lua:3: bad argument #1 to 'sfx' (sound effect 0 to 63 expected, or -1 to stop)",
        "main.lua:4: bad argument #1 to 'sfx' (sound effect 0 to 63 expected, or -1 to stop)",
        "main.lua:5: bad argument #1 to 'sfx' (sound effect 0 to 63 expected, or -1 to stop)",
        "main.lua:6: bad argument #2 to 'sfx' (channel 0, 1, 2 or 3 expected)",
        "main.lua:7: bad argument #2 to 'sfx' (channel 0, 1, 2 or 3 expected)",
        "main.lua:8: bad argument #2 to 'sfx' (channel 2 is the wave channel; sfx 1 is pulse)",
        "main.lua:9: bad argument #2 to 'sfx' (channel 0 is a pulse channel; sfx 3 is noise)",
        "main.lua:10: bad argument #1 to 'sfx' (finite number expected)",
        "main.lua:11: bad argument #1 to 'sfx' (number expected, got string)",
        "main.lua:12: bad argument #1 to 'music' (pattern 0 to 63 expected, or -1 to stop)",
        "main.lua:13: bad argument #1 to 'music' (finite number expected)",
        "main.lua:14: bad argument #1 to 'music' (number expected, got no value)",
    ])
}

@Test func aCartThatStopsWithAnErrorGoesSilent() {
    let cart = soundCart("""
        music(5)
        frame = 0
        function _update() frame = frame + 1 if frame == 2 then error("stop") end end
        """)
    #expect(volumesAfterOneFrame(cart) == [1, 4, 2, 3])
    #expect(volumesAfterOneFrame(cart) == [0, 0, 0, 0])
    #expect(volumesAfterOneFrame(cart) == [0, 0, 0, 0])
}

@Test func aCartWhoseSoundCallRaisedIsStillDeallocated() {
    weak var weakCart: RunningCart?
    do {
        let cart = soundCart("pcall(sfx, 64) pcall(sfx, 1, 4) pcall(sfx, 1, 2) pcall(music, 64)")
        weakCart = cart
    }
    #expect(weakCart == nil)
}
