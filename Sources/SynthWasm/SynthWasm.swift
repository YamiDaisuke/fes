import Synth

// Single-threaded wasm: the worklet calls the exports one at a time on the audio thread.
nonisolated(unsafe) private var registerBytes = [UInt8](repeating: 0, count: APURegisters.byteCount)
nonisolated(unsafe) private var player = FramePlayer()
nonisolated(unsafe) private var samples = [Float](repeating: 0, count: 128)

@_expose(wasm, "registers")
@c
func registersAddress() -> UnsafeMutableRawPointer {
    // Stays valid: nothing resizes registerBytes, so JS can write it in place between render() calls.
    registerBytes.withUnsafeMutableBytes { $0.baseAddress! }
}

@_expose(wasm, "receive")
@c
func receive(frame: UInt32, sampleRate: UInt32) -> Int32 {
    Int32(clamping: player.receive(frame: frame, registers: APURegisters(bytes: registerBytes)!, sampleRate: sampleRate))
}

@_expose(wasm, "render")
@c
func render(sampleRate: UInt32) -> UnsafeRawPointer {
    player.render(into: &samples, sampleRate: sampleRate)
    // Valid until the next render(): only render() writes this private global, so its storage can't move before JS copies it.
    return samples.withUnsafeBytes { $0.baseAddress! }
}

@main
struct SynthWasm {
    static func main() {}
}
