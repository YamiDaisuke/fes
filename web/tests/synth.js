export async function apuRegisters(page, channels, waveTable) {
  return page.evaluate(
    async ([channels, waveTable]) => Array.from((await import("./sound-check.js")).apuRegisters(channels, waveTable)),
    [channels, waveTable],
  );
}

// framesOfDelay in Sources/Synth/FrameQueue.swift, at 48,000 Hz.
const delaySamples = 1600;
const frameStart = 128 + delaySamples;

export async function renderInWorklet(page, registers, sampleCount) {
  const rendered = await page.evaluate(
    async ([registers, contextLength]) => {
      const { createSynthNode } = await import("./audio.js");
      const context = new OfflineAudioContext(1, contextLength, 48000);
      const node = await createSynthNode(context);
      context.suspend(128 / 48000).then(() => {
        // A message isn't delivered while rendering runs, so resume only once the worklet has answered (decision 071).
        node.port.onmessage = () => context.resume();
        node.port.postMessage({ frame: 0, bytes: new Uint8Array(registers), wantsAnswer: true });
      });
      return Array.from((await context.startRendering()).getChannelData(0));
    },
    [registers, frameStart + sampleCount],
  );
  return { beforeFrame: rendered.slice(0, frameStart), afterFrame: rendered.slice(frameStart) };
}
