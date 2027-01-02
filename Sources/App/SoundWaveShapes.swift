import Console
import Editors
import JavaScriptKit

nonisolated(unsafe) private let waveKeys = JSObject.global.document.querySelector("[data-tones='wave']")
nonisolated(unsafe) private var waveShapesOnKeys: [WaveShape] = []

var shownWave: Int {
    Int(soundSelection.brush(for: cart.soundEffects[soundSelection.soundEffect]).tone)
}

func waveSummary(of wave: Int) -> String {
    let heights = cart.waveShapes[wave].heights
    let bar = soundSelection.waveBar
    let isFlat = Set(heights).count == 1
    let use = isFlat ? " makes no sound" : ", used by \(cart.soundEffectCount(hearingWave: wave)) sfx"
    return "Bar \(bar): height \(heights[bar])\nWave \(wave)\(use)"
}

func redrawWaveKeys() {
    guard waveShapesOnKeys != cart.waveShapes else { return }
    waveShapesOnKeys = cart.waveShapes
    for (wave, shape) in cart.waveShapes.enumerated() {
        blit(waveShapeKeyImage(of: shape, wave: wave), into: waveKeys.querySelector("[data-tone='\(wave)'] canvas"))
    }
}
