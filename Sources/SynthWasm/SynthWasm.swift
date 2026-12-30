import Synth

// Single-threaded wasm: the worklet calls the exports one at a time on the audio thread.
nonisolated(unsafe) private var registers = [UInt8](repeating: 0, count: 6)
nonisolated(unsafe) private var pulse = PulseChannel()
nonisolated(unsafe) private var samples = [Float](repeating: 0, count: 128)

@_expose(wasm, "registers")
@c
func registersAddress() -> UnsafeMutableRawPointer {
    // Stays valid: nothing resizes registers, so JS can write it in place between render() calls.
    registers.withUnsafeMutableBytes { $0.baseAddress! }
}

@_expose(wasm, "render")
@c
func render(sampleRate: UInt32) -> UnsafeRawPointer {
    pulse.frequencyIn65536thsOfHz = UInt32(registers[0]) | UInt32(registers[1]) << 8 | UInt32(registers[2]) << 16 | UInt32(registers[3]) << 24
    pulse.volume = registers[4]
    pulse.duty = Duty(rawValue: registers[5] & 3)!
    pulse.render(into: &samples, sampleRate: sampleRate)
    // Valid until the next render(): only render() writes this private global, so its storage can't move before JS copies it.
    return samples.withUnsafeBytes { $0.baseAddress! }
}

@main
struct SynthWasm {
    static func main() {}
}
