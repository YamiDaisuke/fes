import Console
import Editors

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
