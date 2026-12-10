export const halfDuty = 2;

export async function pulseRegisters(page, hz, volume, duty) {
  return page.evaluate(
    async ([hz, volume, duty]) => Array.from((await import("./sound-check.js")).pulseRegisters(hz, volume, duty)),
    [hz, volume, duty],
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
