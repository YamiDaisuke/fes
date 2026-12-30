import JavaScriptKit
import Synth

nonisolated(unsafe) private let audio = JSObject.global.fesAudio
nonisolated(unsafe) private var consoleFrame: UInt32 = 0

func postAudioFrame() {
    _ = audio.post(Double(consoleFrame), JSTypedArray<UInt8>(APURegisters().bytes))
    consoleFrame += 1
}
