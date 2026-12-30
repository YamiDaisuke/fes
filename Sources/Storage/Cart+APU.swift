import Console

extension Cart {
    public var apu: APU {
        var apu = APU()
        apu.soundEffects = soundEffects
        apu.waveShapes = waveShapes
        apu.musicPatterns = musicPatterns
        return apu
    }
}
