import { test, expect } from "@playwright/test";
import { openPaused, runFrames } from "./frames.js";

const volumeOffsets = [4, 10, 16, 22];
const volumes = (frame) => volumeOffsets.map((offset) => frame[offset]);

async function openCartRecordingSound(page, mainLua) {
  await page.addInitScript((mainLua) => {
    window.testCartMainLua = mainLua;
    window.soundFrames = [];
    let recordingAudio;
    Object.defineProperty(window, "fesAudio", {
      get: () => recordingAudio,
      set: (audio) => {
        recordingAudio = { ...audio, post: (frame, bytes) => window.soundFrames.push(Array.from(bytes)) };
      },
    });
  }, mainLua);
  await openPaused(page);
}

async function soundOfFrames(page, count) {
  await runFrames(page, count);
  return page.evaluate(() => window.soundFrames.splice(0));
}

test("pressing A in a cart that calls sfx sends its first step in that same frame", async ({ page }) => {
  await openCartRecordingSound(page, "function _update() if btnp(4) then sfx(0) end end");
  expect((await soundOfFrames(page, 2)).map(volumes)).toEqual([[0, 0, 0, 0], [0, 0, 0, 0]]);

  await page.keyboard.down("KeyZ");
  const [pressed] = await soundOfFrames(page, 1);

  expect(volumes(pressed)).toEqual([12, 0, 0, 0]);
});

test("a sound effect is silent outside the Game view and goes on from the same tick when it comes back", async ({ page }) => {
  await openCartRecordingSound(page, "function _init() sfx(1) end");
  const uninterrupted = await soundOfFrames(page, 20);
  expect(uninterrupted.slice(10).some((frame) => volumes(frame)[0] > 0)).toBe(true);

  await page.reload();
  await expect.poll(() => page.evaluate(() => window.isOneGameFrameQueued())).toBe(true);
  const before = await soundOfFrames(page, 10);
  for (const view of ["Code", "Art", "Map", "Sound", "Help", "Carts"]) {
    await page.getByRole("button", { name: view, exact: true }).click();
    expect((await soundOfFrames(page, 5)).map(volumes), `${view} view`).toEqual(Array(5).fill([0, 0, 0, 0]));
  }
  await page.getByRole("button", { name: "Game", exact: true }).click();
  const after = await soundOfFrames(page, 10);

  expect([...before, ...after]).toEqual(uninterrupted);
});

test("the demo's song starts with its melody, bass and drums", async ({ page }) => {
  await openCartRecordingSound(page, "function _init() music(0) end");
  const [chords, melody, bass, drums] = volumes((await soundOfFrames(page, 1))[0]);

  expect(chords).toBe(0);
  for (const volume of [melody, bass, drums]) expect(volume).toBeGreaterThan(0);
});
