import { readFileSync } from "node:fs";
import { test, expect } from "@playwright/test";
import { pulseRegisters, renderInWorklet } from "./synth.js";

const halfDuty = 2;

function wavSamples(path) {
  const wav = readFileSync(path);
  const samples = [];
  for (let offset = 44; offset < wav.length; offset += 2) samples.push(wav.readInt16LE(offset) / 32768);
  return samples;
}

test("synth.wasm in the worklet renders the native golden sample for sample", async ({ page }) => {
  const golden = wavSamples("Tests/SynthTests/Golden/pulse-440-duty-50.wav");
  await page.goto("/sound-check.html");

  const { beforeWrite, afterWrite } = await renderInWorklet(page, await pulseRegisters(page, 440, 15, halfDuty), golden.length);

  expect(beforeWrite).toEqual(Array(128).fill(0));
  expect(afterWrite).toEqual(golden);
});

test("after a click the audio context runs and the worklet answers in real time", async ({ page }) => {
  await page.goto("/sound-check.html");
  await page.getByRole("button", { name: "Play 440 Hz" }).click();
  await expect
    .poll(() => page.evaluate(async () => {
      const { context, synthNode } = await import("./audio.js");
      return context?.state === "running" && synthNode !== null;
    }))
    .toBe(true);

  const answers = await page.evaluate(async () => {
    const { synthNode } = await import("./audio.js");
    const answers = [];
    const answered = new Promise((resolve) => {
      synthNode.port.onmessage = (event) => {
        answers.push(event.data);
        if (answers.length === 2) resolve();
      };
    });
    synthNode.port.postMessage(new Uint8Array(6));
    await new Promise((resolve) => setTimeout(resolve, 100));
    synthNode.port.postMessage(new Uint8Array(6));
    await answered;
    return answers;
  });

  expect(answers[1]).toBeGreaterThan(answers[0]);
});
