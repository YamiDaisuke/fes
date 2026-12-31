import { test, expect } from "@playwright/test";
import { test as persistentTest } from "./persistent-context.js";
import { openPaused, runFrames } from "./frames.js";
import { canvasPixel, tokenColor } from "./pixels.js";
import { loadCartFromShelf } from "./shelf.js";
import { answerQuestion } from "./ask.js";
import { expectSaveStatus } from "./save-status.js";

const COIN = 1;
const SILENT = 12;
const SILENT_STEP = "0000000";
const C4_AT_VOLUME_12 = "240c000";
const C4_ROW = 23;

async function showSound(page, number = SILENT) {
  await page.locator("#show-sound").click();
  await page.getByRole("slider", { name: "Sound effect" }).fill(String(number));
}

async function openSoundView(page, number) {
  await page.addInitScript(() => localStorage.setItem("fes-install-hint-dismissed", String(Date.now())));
  await page.setViewportSize({ width: 1133, height: 744 });
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await showSound(page, number);
}

function graphMeasures(page) {
  return page.evaluate(() => {
    const graph = document.getElementById("sound-graph");
    const { left, top, bottom } = graph.getBoundingClientRect();
    // 36 notes and 15 half-note volume levels, plus 23 px of effect row and lines (SoundGraphLayout).
    const noteHeight = Math.round((graph.height - 23) / 43.5);
    return { left, top, bottom, columnWidth: (graph.width - 1) / 32, noteHeight };
  });
}

async function press(page, step, row) {
  const { left, top, columnWidth, noteHeight } = await graphMeasures(page);
  await page.mouse.move(left + (step + 0.5) * columnWidth, top + (row + 0.5) * noteHeight);
  await page.mouse.down();
}

async function dragTo(page, step, row) {
  const { left, top, columnWidth, noteHeight } = await graphMeasures(page);
  await page.mouse.move(left + (step + 0.5) * columnWidth, top + (row + 0.5) * noteHeight);
}

async function tapVolumeBar(page, step) {
  const { left, bottom, columnWidth } = await graphMeasures(page);
  await page.mouse.click(left + (step + 0.5) * columnWidth, bottom - 3);
}

async function unsavedSteps(page, number = SILENT) {
  const copy = JSON.parse(await page.evaluate(() => fesStorage.readRecoveryCopy()));
  return copy.files["sounds.sfx"].split("\n")[number].split(" ").slice(4);
}

persistentTest("a fast drag draws every step between; Save keeps it, and Restore brings back a later unsaved Erase", async ({ page }) => {
  await openSoundView(page);
  await press(page, 0, C4_ROW);
  await dragTo(page, 9, C4_ROW - 9);
  await page.mouse.up();
  const risingNotes = Array.from({ length: 10 }, (_, step) => `${(0x24 + step).toString(16)}0c000`);
  expect(await unsavedSteps(page)).toEqual([...risingNotes, ...Array(22).fill(SILENT_STEP)]);

  await page.locator("#show-code").click();
  await page.locator("#cart-name").fill("Drawn");
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expectSaveStatus(page, "Saved Drawn.");
  await page.reload();
  await loadCartFromShelf(page, "Drawn");
  await expect(page.locator("#cart-status")).toHaveText("Loaded Drawn.");
  await showSound(page);
  await page.getByRole("button", { name: "Erase", exact: true }).click();
  await press(page, 1, C4_ROW);
  await dragTo(page, 9, C4_ROW);
  await page.mouse.up();

  await page.reload();
  expect(await answerQuestion(page, "Restore")).toBe("Restore unsaved changes to Drawn?");
  const erasedNotes = risingNotes.slice(1).map((step) => step.replace("0c000", "00000"));
  expect(await unsavedSteps(page)).toEqual([risingNotes[0], ...erasedNotes, ...Array(22).fill(SILENT_STEP)]);
});

test("a tap on the volume bars changes nothing with Draw notes and says where to draw", async ({ page }) => {
  await openSoundView(page, COIN);
  await tapVolumeBar(page, 0);

  await expect(page.locator("#cart-status")).toHaveText("Draw notes: drag over the notes.");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();
});

test("a canceled stroke puts the notes back and leaves the cart without unsaved changes", async ({ page }) => {
  await openSoundView(page);
  await page.evaluate(() => {
    document.getElementById("sound-graph").addEventListener("pointerdown", (event) => (window.strokePointer = event.pointerId));
  });
  await press(page, 0, C4_ROW);
  await dragTo(page, 3, C4_ROW);
  await expect(page.locator("#sound-effect-summary")).toContainText("Silent");
  await page.evaluate(() => {
    const canceled = new PointerEvent("pointercancel", { pointerId: window.strokePointer });
    document.getElementById("sound-graph").dispatchEvent(canceled);
  });
  await dragTo(page, 6, C4_ROW);
  await page.mouse.up();

  await expect(page.locator("#sound-effect-summary")).toContainText("Silent");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();
});

const waysToEndAStroke = {
  "leaving the view": (page) => page.locator("#show-code").evaluate((key) => key.click()),
  "running the cart": (page) => page.locator("#run").evaluate((key) => key.click()),
  "choosing another sound effect": (page) => page.locator("#sound-effect").fill(String(SILENT + 1)),
};

for (const [way, end] of Object.entries(waysToEndAStroke)) {
  test(`${way} mid-stroke keeps what was drawn, and the finger draws no more`, async ({ page }) => {
    await openSoundView(page);
    await press(page, 0, C4_ROW);
    await dragTo(page, 3, C4_ROW);
    await end(page);
    await dragTo(page, 6, C4_ROW);
    await page.mouse.up();

    expect(await unsavedSteps(page)).toEqual([...Array(4).fill(C4_AT_VOLUME_12), ...Array(28).fill(SILENT_STEP)]);
    expect(await unsavedSteps(page, SILENT + 1)).toEqual(Array(32).fill(SILENT_STEP));
  });
}

async function openRecordingSound(page) {
  await page.addInitScript(() => {
    window.testCartMainLua = "function _init() sfx(12) end";
    window.soundFrames = [];
    let recordingAudio;
    Object.defineProperty(window, "fesAudio", {
      get: () => recordingAudio,
      set: (audio) => {
        recordingAudio = { ...audio, post: (frame, bytes) => window.soundFrames.push(Array.from(bytes)) };
      },
    });
  });
  await openPaused(page);
  await showSound(page);
}

async function pulseFrames(page, count) {
  await page.evaluate(() => window.soundFrames.splice(0));
  await runFrames(page, count);
  return page.evaluate(() => window.soundFrames.map((frame) => ({ pitch: frame.slice(0, 4).join(), volume: frame[4] })));
}

const volumes = (frames) => frames.map((frame) => frame.volume);

test("a drawn note is heard for eight frames whatever the speed, and no step is ringed", async ({ page }) => {
  await openRecordingSound(page);
  await showSound(page, COIN);
  await press(page, 0, C4_ROW);
  await page.mouse.up();
  const heard = await pulseFrames(page, 2);
  expect(await canvasPixel(page, "sound-graph", 1, 1)).not.toBe(await tokenColor(page, "--butter"));
  heard.push(...(await pulseFrames(page, 8)));

  expect(volumes(heard)).toEqual([...Array(8).fill(10), 0, 0]);
});

test("Run plays the drawn notes", async ({ page }) => {
  await openRecordingSound(page);
  await press(page, 0, C4_ROW);
  await dragTo(page, 1, C4_ROW);
  await page.mouse.up();
  await page.getByRole("button", { name: "Run" }).click();

  expect(volumes(await pulseFrames(page, 18))).toEqual([...Array(16).fill(12), 0, 0]);
});

test("a note drawn while the sound effect plays is heard in its place, without a preview", async ({ page }) => {
  await openRecordingSound(page);
  await press(page, 0, C4_ROW);
  await dragTo(page, 1, C4_ROW);
  await page.mouse.up();
  await pulseFrames(page, 10);
  await page.getByRole("button", { name: "Play", exact: true }).click();
  const beforeDrawing = await pulseFrames(page, 4);

  await press(page, 1, C4_ROW - 12);
  await page.mouse.up();

  const firstStep = beforeDrawing[0];
  const afterDrawing = await pulseFrames(page, 12);
  expect([...beforeDrawing, ...afterDrawing.slice(0, 4)]).toEqual(Array(8).fill(firstStep));
  expect(new Set(afterDrawing.slice(4).map((frame) => frame.pitch)).size).toBe(1);
  expect(afterDrawing[4].pitch).not.toBe(firstStep.pitch);
  expect(volumes(afterDrawing.slice(4))).toEqual(Array(8).fill(12));
});
