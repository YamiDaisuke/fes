import Console
import Storage

public struct CartSounds: Equatable {
    public var soundEffects: [SoundEffect]
    public var waveShapes: [WaveShape]
    public var musicPatterns: [MusicPattern]
}

extension Cart {
    public var sounds: CartSounds {
        get { CartSounds(soundEffects: soundEffects, waveShapes: waveShapes, musicPatterns: musicPatterns) }
        set {
            soundEffects = newValue.soundEffects
            waveShapes = newValue.waveShapes
            musicPatterns = newValue.musicPatterns
        }
    }
}
