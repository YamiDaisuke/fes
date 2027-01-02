import { test, expect } from "@playwright/test";
import { test as persistentTest } from "./persistent-context.js";
import { answerQuestion } from "./ask.js";
import { expectSaveStatus } from "./save-status.js";
import { press, dragTo } from "./sound-graph.js";
import { SILENT, fader, heardChannels, key, openRecordingSound, openSoundView, saveCutOffAfterSoundEffects, showSound, unsavedFields, unsavedSteps } from "./sound-view.js";

const EIGHT_WAVES = 4;
const SILENT_HEADER = ["p", "08", "00", "00"];
const SILENT_STEP = "0000000";
const C4_AT_VOLUME_12 = "240c000";
const C4_ROW = 23;
const SPEED = "Speed (low is fast)";

const recoveryCopy = (page) => page.evaluate(() => fesStorage.readRecoveryCopy());
const status = (page) => page.locator("#cart-status");

async function drawC4(page, firstStep, lastStep) {
  await press(page, firstStep, C4_ROW);
  await dragTo(page, lastStep, C4_ROW);
  await page.mouse.up();
}

async function dragFader(page, name, from, to) {
  const { x, y, width, height } = await fader(page, name).boundingBox();
  await page.mouse.move(x + from * width, y + height / 2);
  await page.mouse.down();
  await page.mouse.move(x + to * width, y + height / 2, { steps: 8 });
  await page.mouse.up();
}

const unsavedSpeed = async (page) => (await unsavedFields(page))[1];

test("Undo takes back only the last stroke, where it was drawn, and Redo brings it back", async ({ page }) => {
  await openSoundView(page);
  await drawC4(page, 0, 3);
  const firstStroke = await unsavedSteps(page);
  await drawC4(page, 5, 6);
  const bothStrokes = await unsavedSteps(page);
  await showSound(page, SILENT + 1);

  await key(page, "Undo sfx 12 notes").click();
  await expect(status(page)).toHaveText("Undid sfx 12 notes.");
  await expect(fader(page, "Sound effect")).toHaveValue(String(SILENT + 1));
  expect(await unsavedSteps(page)).toEqual(firstStroke);

  await page.keyboard.press("Meta+Shift+z");
  await expect(status(page)).toHaveText("Redid sfx 12 notes.");
  expect(await unsavedSteps(page)).toEqual(bothStrokes);

  await page.keyboard.press("Meta+z");
  await page.keyboard.press("Meta+z");
  expect(await recoveryCopy(page)).toBeNull();
  await expect(key(page, "Undo")).toHaveAttribute("aria-disabled", "true");
});

test("each drag of a fader is one undo step, and so is a held arrow key", async ({ page }) => {
  await openSoundView(page);
  await dragFader(page, SPEED, 0.2, 0.8);
  const speedAfterFirstDrag = await unsavedSpeed(page);
  await dragFader(page, SPEED, 0.8, 0.3);
  expect(await unsavedSpeed(page)).not.toBe(speedAfterFirstDrag);
  await key(page, "Undo sfx 12 speed").click();
  expect(await unsavedSpeed(page)).toBe(speedAfterFirstDrag);
  await key(page, "Undo sfx 12 speed").click();
  expect(await recoveryCopy(page)).toBeNull();

  await fader(page, "Loop end").focus();
  for (let i = 0; i < 3; i++) await page.keyboard.down("ArrowRight");
  await page.keyboard.up("ArrowRight");
  await expect(fader(page, "Loop end")).toHaveValue("3");
  await page.keyboard.press("Meta+z");
  expect(await recoveryCopy(page)).toBeNull();
});

test("undoing a kind change stops the playing sound effect, and Play then uses the old kind's channel", async ({ page }) => {
  await openRecordingSound(page);
  await showSound(page, EIGHT_WAVES);
  await key(page, "Pulse").click();
  await key(page, "Play").click();
  expect(await heardChannels(page)).toEqual(["pulse 0"]);

  await key(page, "Undo sfx 4 kind").click();
  expect(await heardChannels(page)).toEqual([]);
  expect(await recoveryCopy(page)).toBeNull();
  await key(page, "Play").click();
  expect(await heardChannels(page)).toEqual(["wave"]);
});

test("Undo during a stroke takes back that stroke, and the finger draws no more", async ({ page }) => {
  await openSoundView(page);
  await press(page, 0, C4_ROW);
  await dragTo(page, 3, C4_ROW);
  await page.keyboard.press("Meta+z");
  await dragTo(page, 6, C4_ROW);
  await page.mouse.up();

  await expect(status(page)).toHaveText("Undid sfx 12 notes.");
  expect(await recoveryCopy(page)).toBeNull();
});

const changesDuringAStroke = {
  speed: (page) => fader(page, SPEED).fill("20"),
  kind: (page) => key(page, "Noise").dispatchEvent("click"),
};

for (const [edit, change] of Object.entries(changesDuringAStroke)) {
  test(`changing the ${edit} during a stroke is a step of its own, and undoing it keeps the notes`, async ({ page }) => {
    await openSoundView(page);
    await press(page, 0, C4_ROW);
    await dragTo(page, 3, C4_ROW);
    await change(page);
    await dragTo(page, 6, C4_ROW);
    await page.mouse.up();
    expect((await unsavedFields(page)).slice(0, 4)).not.toEqual(SILENT_HEADER);

    await key(page, `Undo sfx 12 ${edit}`).click();
    expect((await unsavedFields(page)).slice(0, 4)).toEqual(SILENT_HEADER);
    expect((await unsavedSteps(page)).slice(0, 5)).toEqual([...Array(4).fill(C4_AT_VOLUME_12), SILENT_STEP]);
    await key(page, "Undo sfx 12 notes").click();
    expect(await recoveryCopy(page)).toBeNull();
  });
}

test("undoing or redoing a kind change that hides the focused control moves focus to the Undo or Redo key", async ({ page }) => {
  await openSoundView(page);
  await key(page, "Wave").click();
  await key(page, "Wave 3").focus();
  await page.keyboard.press("Meta+z");
  await expect(page.locator("#sound-undo")).toBeFocused();
  await expect(page.locator("#sound-undo")).toHaveAttribute("aria-disabled", "true");

  await key(page, "Duty 75 %").focus();
  await page.keyboard.press("Meta+Shift+z");
  await expect(page.locator("#sound-redo")).toBeFocused();

  await fader(page, SPEED).focus();
  await page.keyboard.press("Meta+z");
  await expect(fader(page, SPEED)).toBeFocused();
});

test("undoing a kind change that brings Draw wave back moves focus from the hidden Notes shown to Undo", async ({ page }) => {
  await openSoundView(page, EIGHT_WAVES);
  await key(page, "Draw wave").click();
  await key(page, "Pulse").click();
  await fader(page, "Notes shown").focus();
  await page.keyboard.press("Meta+z");
  await expect(page.locator("#sound-undo")).toBeFocused();
});

test("Undo in Sound takes back a stroke drawn before a Map edit and leaves the map", async ({ page }) => {
  await openSoundView(page);
  await drawC4(page, 0, 0);
  const mapBefore = JSON.parse(await recoveryCopy(page)).files["back.map"];
  await page.locator("#show-map").click();
  await key(page, "Pencil").click();
  await fader(page, "Tile").fill("1");
  await page.locator("#map-canvas").click({ position: { x: 9, y: 9 } });
  const paintedMap = JSON.parse(await recoveryCopy(page)).files["back.map"];
  expect(paintedMap).not.toBe(mapBefore);
  expect((await unsavedSteps(page))[0]).toBe(C4_AT_VOLUME_12);

  await showSound(page);
  await page.keyboard.press("Meta+z");
  expect((await unsavedSteps(page))[0]).toBe(SILENT_STEP);
  expect(JSON.parse(await recoveryCopy(page)).files["back.map"]).toBe(paintedMap);
});

persistentTest("a Save cut off after undoing a saved kind change keeps the recovery copy; restoring it or opening a new cart empties the history", async ({ page }) => {
  await openSoundView(page, EIGHT_WAVES);
  await key(page, "Noise").click();
  await page.locator("#show-code").click();
  await page.locator("#cart-name").fill("Cut");
  await key(page, "Save").click();
  await expectSaveStatus(page, "Saved Cut.");
  await page.locator("#show-sound").click();
  await key(page, "Undo sfx 4 kind").click();
  expect((await unsavedFields(page, EIGHT_WAVES))[0]).toBe("w");

  await saveCutOffAfterSoundEffects(page);
  await page.reload();
  await answerQuestion(page, "Restore");
  await expect(status(page)).toHaveText("Restored unsaved changes to Cut.");
  await showSound(page, EIGHT_WAVES);
  await expect(key(page, "Wave")).toHaveAttribute("aria-pressed", "true");
  await expect(key(page, "Undo")).toHaveAttribute("aria-disabled", "true");

  await key(page, "Noise").click();
  await expect(key(page, "Undo sfx 4 kind")).toHaveAttribute("aria-disabled", "false");
  await page.locator("#show-shelf").click();
  await page.locator("#shelf-new").click();
  await answerQuestion(page, "Discard");
  await page.locator("#show-sound").click();
  await expect(key(page, "Undo")).toHaveAttribute("aria-disabled", "true");
});
