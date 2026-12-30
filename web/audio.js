const synthModule = WebAssembly.compileStreaming(fetch(new URL("synth.wasm", import.meta.url)));

export let context = null;
export let synthNode = null;

let isSoundOn = true;
let muteNode = null;

export async function createSynthNode(audioContext, destination = audioContext.destination) {
  await audioContext.audioWorklet.addModule(new URL("audio-worklet.js", import.meta.url));
  const node = new AudioWorkletNode(audioContext, "synth", { processorOptions: { module: await synthModule } });
  node.connect(destination);
  return node;
}

export function post(frame, bytes, wantsAnswer = false) {
  synthNode?.port.postMessage({ frame, bytes, wantsAnswer });
}

export function setSoundOn(on) {
  isSoundOn = on;
  if (muteNode) muteNode.gain.value = gainFor(on);
}

function gainFor(on) {
  return on ? 1 : 0;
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
  muteNode = new GainNode(context, { gain: gainFor(isSoundOn) });
  muteNode.connect(context.destination);
  synthNode = await createSynthNode(context, muteNode);
}
