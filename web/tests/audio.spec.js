import { readFileSync } from "node:fs";
import { test, expect } from "@playwright/test";
import { apuRegisters, renderInWorklet } from "./synth.js";

function wavSamples(path) {
  const wav = readFileSync(path);
  const samples = [];
  for (let offset = 44; offset < wav.length; offset += 2) samples.push(wav.readInt16LE(offset) / 32768);
  return samples;
}

test("synth.wasm in the worklet renders the native all-four golden sample for sample", async ({ page }) => {
  const golden = wavSamples("Tests/SynthTests/Golden/all-four.wav");
  await page.goto("/sound-check.html");
  const channels = [
    { hz: 440, volume: 15, tone: 2 },
    { hz: 660, volume: 15, tone: 1 },
    { hz: 220, volume: 15, tone: 0 },
    { hz: 12000, volume: 15, tone: 0 },
  ];
  const rampTable = Array.from({ length: 32 }, (_, i) => Math.floor(i / 2));

  const { beforeWrite, afterWrite } = await renderInWorklet(page, await apuRegisters(page, channels, rampTable), golden.length);

  expect(beforeWrite).toEqual(Array(128).fill(0));
  expect(afterWrite).toEqual(golden);
});

test("after a click the audio context runs and the worklet answers in real time", async ({ page }) => {
  await page.goto("/sound-check.html");
  await page.getByRole("button", { name: "A4 440 Hz" }).click();
  await expect
    .poll(() => page.evaluate(async () => {
      const { context, synthNode } = await import("./audio.js");
      return context?.state === "running" && synthNode !== null;
    }))
    .toBe(true);

  const [firstAnswer, laterAnswer] = await page.evaluate(async () => {
    const { synthNode } = await import("./audio.js");
    const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
    const answers = [];
    synthNode.port.onmessage = (event) => answers.push(event.data);
    while (answers.length === 0 || answers.at(-1) <= answers[0]) {
      synthNode.port.postMessage(new Uint8Array(56));
      await wait(20);
    }
    return [answers[0], answers.at(-1)];
  });

  expect(laterAnswer).toBeGreaterThan(firstAnswer);
});

test("tick statistics give median, 95th percentile, worst gap and delay needed", async ({ page }) => {
  await page.goto("/sound-check.html");
  const gaps = [...Array.from({ length: 19 }, (_, k) => 800 + 10 * k), 2000];
  const arrivals = [0];
  for (const gap of gaps) arrivals.push(arrivals.at(-1) + gap);

  const statistics = await page.evaluate(async (arrivals) => {
    const { tickStatistics } = await import("./sound-check.js");
    return tickStatistics(arrivals, 48000);
  }, arrivals);

  expect(statistics.median).toBeCloseTo(890 / 48, 6);
  expect(statistics.p95).toBeCloseTo(980 / 48, 6);
  expect(statistics.worst).toBeCloseTo(2000 / 48, 6);
  expect(statistics.delayNeeded).toBeCloseTo((800 * 19 + 10 * 171 + 2000 - 800 * 20) / 48, 6);
});

test("the tick check fills in its numbers after ten seconds", async ({ page }) => {
  test.setTimeout(30_000);
  await page.goto("/sound-check.html");

  await page.getByRole("button", { name: "Start" }).click();

  await expect(page.locator("#tick-result")).toHaveText(
    /median \d+\.\d ms, 95th percentile \d+\.\d ms, worst \d+\.\d ms\. Delay needed \d+\.\d ms/,
    { timeout: 20_000 },
  );
});

test("answers to tone keys before, during and after the tick check don't count in it", async ({ page }) => {
  test.setTimeout(30_000);
  await page.goto("/sound-check.html");
  await page.getByRole("button", { name: "A4 440 Hz" }).click();
  await expect.poll(() => page.evaluate(async () => (await import("./audio.js")).synthNode !== null)).toBe(true);
  await page.getByRole("button", { name: "Duty 25 %" }).click();
  await page.getByRole("button", { name: "Stop" }).click();

  await page.getByRole("button", { name: "Start" }).click();
  await page.getByRole("button", { name: "A5 880 Hz" }).click();
  const tickResult = page.locator("#tick-result");
  await expect(tickResult).toHaveText(/Posts (\d+), answers \1\. Gaps/, { timeout: 20_000 });
  const finalResult = await tickResult.textContent();

  await page.getByRole("button", { name: "Stop" }).click();
  await page.getByRole("button", { name: "Duty 50 %" }).click();
  await page.locator("#tap-pad").click();
  await expect(page.locator("#tap-result")).toHaveText(/Last taps/);
  await expect(tickResult).toHaveText(finalResult);
});
