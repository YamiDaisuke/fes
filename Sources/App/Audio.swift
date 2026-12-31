import JavaScriptKit
import Synth

nonisolated(unsafe) private let audio = JSObject.global.fesAudio
nonisolated(unsafe) private var consoleFrame: UInt32 = 0

func postAudioFrame() {
    let registers = switch shownView {
    case .game: runningCart.apuRegisters
    case .sound: tickSoundView()
    case .code, .art, .map, .shelf, .help: APURegisters()
    }
    _ = audio.post(Double(consoleFrame), JSTypedArray<UInt8>(registers.bytes))
    consoleFrame += 1
}
