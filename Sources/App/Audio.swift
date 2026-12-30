import JavaScriptKit
import Synth

nonisolated(unsafe) private let audio = JSObject.global.fesAudio
nonisolated(unsafe) private var consoleFrame: UInt32 = 0

func postAudioFrame() {
    let registers = shownView == .game ? runningCart.apuRegisters : APURegisters()
    _ = audio.post(Double(consoleFrame), JSTypedArray<UInt8>(registers.bytes))
    consoleFrame += 1
}
