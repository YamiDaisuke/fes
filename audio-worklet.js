// APURegisters.byteCount in Sources/Synth/APURegisters.swift, so an oversized write throws instead of overwriting the wasm heap.
const registerByteCount = 56;

class SynthProcessor extends AudioWorkletProcessor {
  constructor(options) {
    super();
    const module = options.processorOptions.module;
    const wasi = {};
    for (const { module: namespace, name } of WebAssembly.Module.imports(module)) {
      wasi[namespace] ??= {};
      wasi[namespace][name] = () => {
        throw new Error(`synth.wasm called ${namespace}.${name}`);
      };
    }
    this.synth = new WebAssembly.Instance(module, wasi).exports;
    this.port.onmessage = ({ data: { frame, bytes, wantsAnswer } }) => {
      new Uint8Array(this.synth.memory.buffer, this.synth.registers(), registerByteCount).set(bytes);
      const samplesEarly = this.synth.receive(frame, sampleRate);
      if (wantsAnswer) this.port.postMessage({ frame, arrival: currentFrame, samplesEarly });
    };
  }

  process(inputs, outputs) {
    const address = this.synth.render(sampleRate);
    outputs[0][0].set(new Float32Array(this.synth.memory.buffer, address, 128));
    return true;
  }
}

registerProcessor("synth", SynthProcessor);
