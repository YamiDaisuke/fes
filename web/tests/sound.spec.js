import { test, expect } from "@playwright/test";
import { openPaused, runFrames } from "./frames.js";
import { canvasPixel, tokenColor } from "./pixels.js";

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

async function playCoinInSoundView(page) {
  await page.getByRole("button", { name: "Sound", exact: true }).click();
  await page.getByRole("slider", { name: "Sound effect" }).fill("1");
  await page.getByRole("button", { name: "Play", exact: true }).click();
}

test("Play in the Sound view sends the chosen sound effect step by step", async ({ page }) => {
  await openCartRecordingSound(page, "");
  await playCoinInSoundView(page);

  const coin = await soundOfFrames(page, 6);
  const pitches = coin.map((frame) => frame.slice(0, 4).join());

  expect(coin.map(volumes)).toEqual(Array(6).fill([10, 0, 0, 0]));
  expect(new Set(pitches.slice(0, 5)).size).toBe(1);
  expect(pitches[5]).not.toBe(pitches[0]);
});

const waysToStop = {
  "pressing Stop": (page) => page.getByRole("button", { name: "Stop", exact: true }).click(),
  "choosing another sound effect": (page) => page.getByRole("slider", { name: "Sound effect" }).fill("2"),
  "switching to Music": (page) => page.getByRole("button", { name: "Music", exact: true }).click(),
  "leaving the view and coming back": async (page) => {
    await page.getByRole("button", { name: "Code", exact: true }).click();
    await page.getByRole("button", { name: "Sound", exact: true }).click();
  },
};

for (const [way, stop] of Object.entries(waysToStop)) {
  test(`${way} stops the sound effect playing in the Sound view`, async ({ page }) => {
    await openCartRecordingSound(page, "");
    await playCoinInSoundView(page);
    expect(volumes((await soundOfFrames(page, 1))[0])).toEqual([10, 0, 0, 0]);

    await stop(page);

    expect((await soundOfFrames(page, 2)).map(volumes)).toEqual(Array(2).fill([0, 0, 0, 0]));
  });
}

test("the ring follows the playing step on screen until Stop, and the controls aren't redrawn", async ({ page }) => {
  await openPaused(page);
  await page.getByRole("button", { name: "Sound", exact: true }).click();
  await page.getByRole("slider", { name: "Sound effect" }).fill("1");
  const columnWidth = await page.evaluate(() => (document.getElementById("sound-graph").width - 1) / 32);
  const topOfFirstTwoSteps = () => Promise.all([0, 1].map((step) => canvasPixel(page, "sound-graph", step * columnWidth + 1, 1)));
  const [background] = await topOfFirstTwoSteps();
  const ring = await tokenColor(page, "--butter");
  await page.evaluate(() => {
    window.controlChanges = 0;
    new MutationObserver((changes) => (window.controlChanges += changes.length)).observe(
      document.getElementById("sound-controls"),
      { subtree: true, childList: true, attributes: true, characterData: true },
    );
  });

  await page.getByRole("button", { name: "Play", exact: true }).click();
  await runFrames(page, 2);
  expect(await topOfFirstTwoSteps()).toEqual([ring, background]);

  const coinTicksPerStep = 5;
  await runFrames(page, coinTicksPerStep);
  expect(await topOfFirstTwoSteps()).toEqual([background, ring]);

  await page.getByRole("button", { name: "Stop", exact: true }).click();
  expect(await topOfFirstTwoSteps()).toEqual([background, background]);
  expect(await page.evaluate(() => window.controlChanges)).toBe(0);
});

async function playInSoundViewWhileSoundIsOff(page) {
  await page.addInitScript(() => localStorage.setItem("fes-sound", "off"));
  await openPaused(page);
  await playCoinInSoundView(page);
  await expect(page.locator("#cart-status")).toHaveText("Sound is off: turn it on in Game.");
}

test("Play while sound is off says where to turn it on, all of it readable where the deck's readout is narrowest", async ({ page }) => {
  await page.setViewportSize({ width: 984, height: 744 });
  await playInSoundViewWhileSoundIsOff(page);

  expect(await page.locator("#cart-status").evaluate((element) => element.scrollHeight - element.clientHeight)).toBe(0);
});

test("turning sound on clears the message that it is off, but no newer message", async ({ page }) => {
  const readout = page.locator("#cart-status");
  const soundKey = page.getByRole("button", { name: "Sound on", exact: true });
  await playInSoundViewWhileSoundIsOff(page);
  await page.getByRole("button", { name: "Game", exact: true }).click();
  await soundKey.click();
  await expect(readout).toBeEmpty();

  await soundKey.click();
  await page.getByRole("button", { name: "Set label", exact: true }).click();
  await soundKey.click();
  await expect(readout).toHaveText("Label set. Save to keep it.");
});
