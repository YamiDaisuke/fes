export async function apuRegisters(page, channels, waveTable) {
  return page.evaluate(
    async ([channels, waveTable]) => Array.from((await import("./sound-check.js")).apuRegisters(channels, waveTable)),
    [channels, waveTable],
  );
}

export async function renderInWorklet(page, registers, sampleCount) {
  const rendered = await page.evaluate(
    async ([registers, sampleCount]) => {
      const { createSynthNode } = await import("./audio.js");
      const context = new OfflineAudioContext(1, 128 + sampleCount, 48000);
      const node = await createSynthNode(context);
      context.suspend(128 / 48000).then(() => {
        // A message isn't delivered while rendering runs, so resume only once the worklet has answered (decision 071).
        node.port.onmessage = () => context.resume();
        node.port.postMessage(new Uint8Array(registers));
      });
      return Array.from((await context.startRendering()).getChannelData(0));
    },
    [registers, sampleCount],
  );
  return { beforeWrite: rendered.slice(0, 128), afterWrite: rendered.slice(128) };
}
