const synthModule = WebAssembly.compileStreaming(fetch(new URL("synth.wasm", import.meta.url)));

export let context = null;
export let synthNode = null;
let latestBytes = null;

export async function createSynthNode(audioContext) {
  await audioContext.audioWorklet.addModule(new URL("audio-worklet.js", import.meta.url));
  const node = new AudioWorkletNode(audioContext, "synth", { processorOptions: { module: await synthModule } });
  node.connect(audioContext.destination);
  return node;
}

export function post(bytes) {
  latestBytes = bytes;
  synthNode?.port.postMessage(bytes);
}

// WebKit counts only these as user activation; a touch pointerdown isn't one.
for (const type of ["pointerup", "click", "keydown"]) document.addEventListener(type, unlock, { capture: true });

async function unlock() {
  if (context) {
    if (context.state !== "running") context.resume();
    return;
  }
  context = new AudioContext();
  context.resume();
  synthNode = await createSynthNode(context);
  if (latestBytes) synthNode.port.postMessage(latestBytes);
}
