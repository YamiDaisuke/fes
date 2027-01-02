import { test, expect } from "@playwright/test";
import { runFrames } from "./frames.js";
import { press as pressNote } from "./sound-graph.js";
import { fader, key, openRecordingSound, showSound } from "./sound-view.js";

const EIGHT_WAVES = 4;
const FIRST_WAVE_HEARD = 0;
const C4_ROW = 23;
const FRAMES_OF_LAST_STEP = 8;
const RISING_LINE = "00112233445566778899aabbccddeeff";
const FALLING_LINE = "ffeeddccbbaa99887766554433221100";

const recoveryCopy = (page) => page.evaluate(() => fesStorage.readRecoveryCopy());
const unsavedShapes = async (page) => JSON.parse(await recoveryCopy(page)).files["waves.hex"].trim().split("\n");

async function moveToBar(page, bar, height) {
  const graph = await page.locator("#sound-graph").boundingBox();
  const barWidth = (graph.width - 1) / 32;
  const levelHeight = (graph.height - 1) / 16;
  await page.mouse.move(graph.x + (bar + 0.5) * barWidth, graph.y + (15 - height + 0.5) * levelHeight);
}

async function holdStroke(page, [firstBar, firstHeight], [lastBar, lastHeight]) {
  await moveToBar(page, firstBar, firstHeight);
  await page.mouse.down();
  await moveToBar(page, lastBar, lastHeight);
}

async function openDrawWave(page, wave) {
  await openRecordingSound(page);
  await showSound(page, EIGHT_WAVES);
  await key(page, `Wave ${wave}`).click();
  await key(page, "Draw wave").click();
}

async function waveFrames(page, count) {
  await page.evaluate(() => window.soundFrames.splice(0));
  await runFrames(page, count);
  return page.evaluate(() => window.soundFrames.map((frame) => ({
    volume: frame[16],
    shape: frame.slice(24, 56).map((height) => height.toString(16)).join(""),
  })));
}

test("a held stroke plays the shape as it is drawn, and lifting the finger ends the note", async ({ page }) => {
  await openDrawWave(page, 3);
  await holdStroke(page, [0, 0], [31, 0]);
  expect(await waveFrames(page, 20)).toEqual(Array(20).fill({ volume: 12, shape: "0".repeat(32) }));
  await moveToBar(page, 0, 15);
  const heard = await waveFrames(page, 20);
  await page.mouse.up();

  expect(heard).toEqual(Array(20).fill({ volume: 12, shape: FALLING_LINE }));
  const afterLifting = await waveFrames(page, 20);
  expect(afterLifting.slice(FRAMES_OF_LAST_STEP).every((frame) => frame.volume === 0)).toBe(true);
  expect((await unsavedShapes(page))[3]).toBe(FALLING_LINE);
});

const waysToEndTheNote = {
  "canceling the stroke": (page) => page.locator("#sound-graph").evaluate((graph) =>
    graph.dispatchEvent(new PointerEvent("pointercancel", { pointerId: window.strokePointer }))),
  "the app going to the background": (page) => page.evaluate(() => document.dispatchEvent(new Event("visibilitychange"))),
  "choosing another tool": (page) => key(page, "Erase").evaluate((tool) => tool.click()),
  "pressing Undo": (page) => page.keyboard.press("Meta+z"),
};

for (const [way, end] of Object.entries(waysToEndTheNote)) {
  test(`${way} ends the held note while the finger is still down`, async ({ page }) => {
    await openDrawWave(page, 3);
    await page.evaluate(() => document.addEventListener("pointerdown", (event) => (window.strokePointer = event.pointerId)));
    await holdStroke(page, [0, 0], [9, 0]);
    expect((await waveFrames(page, 1))[0].volume).toBe(12);

    await end(page);
    await moveToBar(page, 20, 0);
    expect((await waveFrames(page, 20)).slice(FRAMES_OF_LAST_STEP).every((frame) => frame.volume === 0)).toBe(true);
  });
}

test("a shape drawn while its sound effect plays is heard in it at once, and so is its Undo", async ({ page }) => {
  await openDrawWave(page, FIRST_WAVE_HEARD);
  await key(page, "Play").click();
  const [before] = await waveFrames(page, 2);
  await holdStroke(page, [0, 0], [31, 15]);
  const [whileDrawing] = await waveFrames(page, 2);
  await page.mouse.up();
  await key(page, "Undo wave 0").click();
  const [undone] = await waveFrames(page, 2);

  expect(whileDrawing).toEqual({ volume: before.volume, shape: RISING_LINE });
  expect(undone).toEqual(before);
  expect(await recoveryCopy(page)).toBeNull();
});

test("Run plays the drawn shape", async ({ page }) => {
  await openRecordingSound(page);
  await key(page, "Wave").click();
  await pressNote(page, 0, C4_ROW);
  await page.mouse.up();
  await key(page, "Draw wave").click();
  await holdStroke(page, [0, 0], [31, 15]);
  await page.mouse.up();
  await key(page, "Run").click();

  expect((await waveFrames(page, 2))[0]).toEqual({ volume: 12, shape: RISING_LINE });
});

test("another wave key pressed mid-stroke keeps the first shape's stroke and leaves the second shape alone", async ({ page }) => {
  await openDrawWave(page, 3);
  await holdStroke(page, [0, 0], [9, 0]);
  await key(page, "Wave 2").evaluate((wave) => wave.click());
  await moveToBar(page, 31, 8);
  await page.mouse.up();

  const shapes = await unsavedShapes(page);
  expect(shapes[3]).toBe("0".repeat(10) + "edcba87543210000123457");
  expect(shapes[2]).toBe("f".repeat(16) + "0".repeat(16));
});

test("on a pulse sound effect Draw wave gives way to Draw notes, and undoing the kind change brings it back", async ({ page }) => {
  await openDrawWave(page, 3);
  await key(page, "Pulse").click();
  await expect(key(page, "Draw notes")).toHaveAttribute("aria-pressed", "true");
  await expect(fader(page, "Notes shown")).toBeVisible();
  // Playwright won't click an aria-disabled key without force.
  await key(page, "Draw wave").click({ force: true });
  await expect(page.locator("#cart-status")).toHaveText("Draw wave: only for wave sounds.");

  const shapesBefore = await unsavedShapes(page);
  await pressNote(page, 0, C4_ROW);
  await page.mouse.up();
  expect(await unsavedShapes(page)).toEqual(shapesBefore);
  await key(page, "Undo sfx 4 notes").click();

  await key(page, "Undo sfx 4 kind").click();
  await expect(key(page, "Draw wave")).toHaveAttribute("aria-pressed", "true");
  await expect(page.locator("#sound-effect-summary")).toContainText("Wave 3, used by 1 sfx");
});

test("Bar, Height and Set bar change one bar from the keyboard and play the shape briefly, apart from Step and Volume", async ({ page }) => {
  await openRecordingSound(page);
  await showSound(page, EIGHT_WAVES);
  await fader(page, "Step").fill("6");
  await fader(page, "Volume").fill("9");
  await key(page, "Wave 3").click();
  await key(page, "Draw wave").click();

  await fader(page, "Bar").focus();
  for (let i = 0; i < 5; i++) await page.keyboard.press("ArrowRight");
  await expect(fader(page, "Bar")).toHaveAttribute("aria-valuetext", "5, height 14");
  await fader(page, "Height").focus();
  await page.keyboard.press("Home");
  const keyPixelAboveLowestLevel = () =>
    key(page, "Wave 3").locator("canvas").evaluate((picture) =>
      picture.getContext("2d").getImageData(5, 14, 1, 1).data.join());
  const pixelOfHighBar = await keyPixelAboveLowestLevel();
  await key(page, "Set bar").focus();
  await page.keyboard.press("Enter");
  expect(await keyPixelAboveLowestLevel()).not.toBe(pixelOfHighBar);

  const sineWithBar5At0 = "8abcd0ffffedcba87543210000123457";
  const heard = await waveFrames(page, 20);
  expect(heard.slice(0, 2)).toEqual(Array(2).fill({ volume: 12, shape: sineWithBar5At0 }));
  expect(heard.slice(FRAMES_OF_LAST_STEP).every((frame) => frame.volume === 0)).toBe(true);
  expect((await unsavedShapes(page))[3]).toBe(sineWithBar5At0);
  await expect(fader(page, "Bar")).toHaveAttribute("aria-valuetext", "5, height 0");

  await key(page, "Draw notes").click();
  await expect(fader(page, "Step")).toHaveValue("6");
  await expect(fader(page, "Volume")).toHaveValue("9");
  await page.keyboard.press("Meta+z");
  expect(await recoveryCopy(page)).toBeNull();
});
