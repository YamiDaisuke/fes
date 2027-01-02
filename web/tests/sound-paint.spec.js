import { test, expect } from "@playwright/test";
import { test as persistentTest } from "./persistent-context.js";
import { openPaused, runFrames } from "./frames.js";
import { canvasPixel, tokenColor } from "./pixels.js";
import { loadCartFromShelf } from "./shelf.js";
import { answerQuestion } from "./ask.js";
import { expectSaveStatus } from "./save-status.js";
import { graphMeasures, press, dragTo } from "./sound-graph.js";

const COIN = 1;
const DRUM = 2;
const EIGHT_WAVES = 4;
const BASS_IN_MUSIC = 10;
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

async function tapVolumeBar(page, step) {
  const { left, bottom, columnWidth } = await graphMeasures(page);
  await page.mouse.click(left + (step + 0.5) * columnWidth, bottom - 3);
}

async function unsavedFields(page, number = SILENT) {
  const copy = JSON.parse(await page.evaluate(() => fesStorage.readRecoveryCopy()));
  return copy.files["sounds.sfx"].split("\n")[number].split(" ");
}

const unsavedSteps = async (page, number) => (await unsavedFields(page, number)).slice(4);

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

test("a drag on the graph never scrolls the page on an iPad", async ({ page }) => {
  await openSoundView(page);
  await expect(page.locator("#sound-graph")).toHaveCSS("touch-action", "none");
});

test("a tap on the volume bars changes nothing with Draw notes and says where to draw", async ({ page }) => {
  await openSoundView(page, COIN);
  await tapVolumeBar(page, 0);

  await expect(page.locator("#cart-status")).toHaveText("Draw notes: drag over the notes.");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();
});

test("a canceled stroke puts the notes and the readout back and leaves the cart without unsaved changes", async ({ page }) => {
  await openSoundView(page, COIN);
  await page.evaluate(() => {
    document.getElementById("sound-graph").addEventListener("pointerdown", (event) => (window.strokePointer = event.pointerId));
  });
  await press(page, 0, C4_ROW);
  await dragTo(page, 3, C4_ROW);
  await page.evaluate(() => {
    const canceled = new PointerEvent("pointercancel", { pointerId: window.strokePointer });
    document.getElementById("sound-graph").dispatchEvent(canceled);
  });
  await dragTo(page, 6, C4_ROW);
  await page.mouse.up();

  await expect(page.locator("#sound-effect-summary")).toContainText("Step 0: B5, vol. 10");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();
});

const waysToEndAStroke = {
  "leaving the view": (page) => page.locator("#show-code").evaluate((key) => key.click()),
  "running the cart": (page) => page.locator("#run").evaluate((key) => key.click()),
  "choosing another sound effect": (page) => page.locator("#sound-effect").fill(String(SILENT + 1)),
  "pressing Sound": (page) => page.locator("#show-sound").evaluate((key) => key.click()),
  "choosing other notes to show": (page) => page.locator("#sound-shown-notes").fill("30"),
  "switching to Music": (page) => page.locator("#sound-editor [data-editor='music']").evaluate((key) => key.click()),
  "moving the Note fader": (page) => page.locator("#sound-note").fill("60"),
  "pressing Set note": (page) => page.locator("#sound-step-set").evaluate((key) => key.click()),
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

const fader = (page, name) => page.getByRole("slider", { name, exact: true });
const key = (page, name) => page.getByRole("button", { name, exact: true });

async function pressKey(page, name, times = 1) {
  for (let i = 0; i < times; i++) await page.keyboard.press(name);
}

test("Step, Note, Volume and Set note set a step from the keyboard alone", async ({ page }) => {
  await openSoundView(page);
  await fader(page, "Step").focus();
  await pressKey(page, "ArrowRight", 2);
  await pressKey(page, "Tab");
  await pressKey(page, "ArrowRight", 3);
  await pressKey(page, "Tab");
  await pressKey(page, "ArrowLeft");
  await pressKey(page, "Tab");
  await expect(key(page, "Set note")).toBeFocused();
  await pressKey(page, "Enter");

  expect(await unsavedSteps(page)).toEqual([SILENT_STEP, SILENT_STEP, "270b000", ...Array(29).fill(SILENT_STEP)]);
  await expect(fader(page, "Step")).toHaveAttribute("aria-valuetext", "2, D#4, volume 11");
});

test("Set volume changes only the step's volume, and Erase step silences it", async ({ page }) => {
  await openSoundView(page);
  await press(page, 5, C4_ROW);
  await page.mouse.up();

  await key(page, "Draw volume").click();
  await fader(page, "Volume").fill("3");
  await key(page, "Set volume").click();
  expect((await unsavedSteps(page))[5]).toBe("2403000");

  await key(page, "Erase").click();
  await key(page, "Erase step").click();
  await expect(fader(page, "Step")).toHaveAttribute("aria-valuetext", "5, silent");
});

test("Draw volume and Set volume start a step that never had a note at C4", async ({ page }) => {
  await openSoundView(page);
  await key(page, "Draw volume").click();
  await tapVolumeBar(page, 5);
  await fader(page, "Step").fill("6");
  await fader(page, "Volume").fill("3");
  await key(page, "Set volume").click();

  expect((await unsavedSteps(page)).slice(4, 8)).toEqual([SILENT_STEP, "2401000", "2403000", SILENT_STEP]);
});

test("a note drawn a semitone off is corrected with the Note fader and Set note", async ({ page }) => {
  await openSoundView(page);
  await press(page, 5, C4_ROW - 1);
  await page.mouse.up();

  await fader(page, "Note").focus();
  await pressKey(page, "ArrowLeft");
  await key(page, "Set note").click();

  expect((await unsavedSteps(page))[5]).toBe(C4_AT_VOLUME_12);
});

test("Draw notes and Set note write the brush's tone and effect, held to what the sound effect allows", async ({ page }) => {
  await openSoundView(page, EIGHT_WAVES);
  await key(page, "Wave 6").click();
  await key(page, "Fade out").click();
  await fader(page, "Length").fill("9");
  await fader(page, "Step").fill("3");
  await key(page, "Set note").click();
  expect((await unsavedSteps(page, EIGHT_WAVES))[3]).toBe("246c509");

  const drumSpeed = 4;
  await showSound(page, DRUM);
  await expect(key(page, "Short noise")).toHaveAttribute("aria-pressed", "true");
  await expect(fader(page, "Length")).toHaveAttribute("max", String(drumSpeed));
  await press(page, 5, C4_ROW);
  await page.mouse.up();
  expect((await unsavedSteps(page, DRUM))[5]).toBe("241c500");
  await fader(page, "Step").fill("6");
  await key(page, "Set note").click();
  expect((await unsavedSteps(page, DRUM))[6]).toBe("241c500");

  await showSound(page, EIGHT_WAVES);
  await expect(key(page, "Wave 6")).toHaveAttribute("aria-pressed", "true");
  await expect(fader(page, "Length")).toHaveValue("9");
});

test("an arpeggio starts as a major chord, and each fader changes only its own note", async ({ page }) => {
  await openSoundView(page);
  await key(page, "Arpeggio").click();
  await key(page, "Set note").click();
  expect((await unsavedSteps(page))[0]).toBe("240c347");

  await fader(page, "2nd note").fill("3");
  await fader(page, "3rd note").fill("12");
  await key(page, "Set note").click();
  expect((await unsavedSteps(page))[0]).toBe("240c33c");
});

test("Speed, Loop start and Loop end reach the cart, and the readout says that speed 1 mutes fades", async ({ page }) => {
  await openSoundView(page);
  await fader(page, "Loop start").fill("4");
  await fader(page, "Loop end").fill("8");
  await expect(page.locator("#sound-loop")).toContainText("to step 7");
  await fader(page, "Speed (low is fast)").fill("63");
  expect((await unsavedFields(page)).slice(0, 4)).toEqual(["p", "ff", "04", "08"]);

  await key(page, "Fade in").click();
  await key(page, "Set note").click();
  await expect(page.locator("#sound-effect-summary")).toContainText("Duty 12.5 %, fade in");
  await fader(page, "Speed (low is fast)").fill("0");
  await expect(page.locator("#sound-effect-summary")).toContainText("Speed 1 mutes fades");
});

test("a sound effect that music plays keeps its kind and names the pattern; choosing another one clears only that message", async ({ page }) => {
  await openSoundView(page, BASS_IN_MUSIC);
  // Playwright won't click an aria-disabled key without force.
  await key(page, "Pulse").click({ force: true });
  await expect(page.locator("#cart-status")).toHaveText("Stays wave for music pattern 0.");
  await expect(key(page, "Wave")).toHaveAttribute("aria-pressed", "true");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();

  await showSound(page, EIGHT_WAVES);
  await expect(page.locator("#cart-status")).toHaveText("");
  await key(page, "Noise").click();
  await expect(key(page, "Noise")).toHaveAttribute("aria-pressed", "true");
  expect((await unsavedFields(page, EIGHT_WAVES))[0]).toBe("n");

  await showSound(page, BASS_IN_MUSIC);
  await key(page, "Erase").click();
  await showSound(page, EIGHT_WAVES);
  await expect(page.locator("#cart-status")).toHaveText("Erase: drag over steps.");
});

persistentTest("a Save cut off right after the sound effects, with a changed kind, leaves a cart that loads and a recovery copy", async ({ page }) => {
  await openSoundView(page, EIGHT_WAVES);
  await page.locator("#show-code").click();
  await page.locator("#cart-name").fill("Cut");
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expectSaveStatus(page, "Saved Cut.");

  for (const [kind, answer, status] of [["Noise", "Discard", "Loaded Cut."], ["Pulse", "Restore", "Restored unsaved changes to Cut."]]) {
    await showSound(page, EIGHT_WAVES);
    await key(page, kind).click();
    await page.evaluate(() => {
      const createWritable = FileSystemFileHandle.prototype.createWritable;
      let isCutOff = false;
      FileSystemFileHandle.prototype.createWritable = async function (...options) {
        if (isCutOff) throw new Error("cut off");
        isCutOff = this.name === "sounds.sfx";
        return createWritable.apply(this, options);
      };
    });
    await page.getByRole("button", { name: "Save", exact: true }).click();
    await expectSaveStatus(page, "Can't save: Error: cut off");
    await page.reload();
    expect(await answerQuestion(page, answer)).toBe("Restore unsaved changes to Cut?");
    if (answer === "Discard") await loadCartFromShelf(page, "Cut");
    await expect(page.locator("#cart-status")).toHaveText(status);
    await showSound(page, EIGHT_WAVES);
    await expect(key(page, kind)).toHaveAttribute("aria-pressed", "true");
  }
});

test("the notes shown follow the Note fader to the highest note", async ({ page }) => {
  await openSoundView(page);
  await fader(page, "Note").focus();
  await pressKey(page, "End");
  await expect(fader(page, "Notes shown")).toHaveAttribute("aria-valuetext", "C6 to B8");
});

test("the step's column is ringed while the step's controls have focus, until a press on the graph", async ({ page }) => {
  await openSoundView(page);
  const { columnWidth } = await graphMeasures(page);
  const topOfStep5 = () => canvasPixel(page, "sound-graph", 5 * columnWidth + 1, 1);
  const butter = await tokenColor(page, "--butter");

  await fader(page, "Step").fill("5");
  await fader(page, "Step").focus();
  await expect.poll(topOfStep5).toBe(butter);

  await press(page, 5, C4_ROW);
  await page.mouse.up();
  await expect.poll(topOfStep5).not.toBe(butter);
});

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

async function heardChannels(page) {
  await pulseFrames(page, 4);
  return page.evaluate(() => {
    const volumeOf = (frame, channel) => frame[channel * 6 + 4];
    return ["pulse 0", "pulse 1", "wave", "noise"].filter((_, channel) => window.soundFrames.some((frame) => volumeOf(frame, channel) > 0));
  });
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

test("Play pressed during a stroke plays the whole sound effect, with what is drawn next in it", async ({ page }) => {
  await openRecordingSound(page);
  await press(page, 0, C4_ROW);
  await dragTo(page, 3, C4_ROW);
  await page.locator("#sound-play").evaluate((key) => key.click());
  await dragTo(page, 4, C4_ROW);

  expect(volumes(await pulseFrames(page, 42))).toEqual([...Array(40).fill(12), 0, 0]);
});

test("changing the kind stops the playing sound effect, and Play then plays it on the new kind's channel", async ({ page }) => {
  await openRecordingSound(page);
  await press(page, 0, C4_ROW);
  await dragTo(page, 3, C4_ROW);
  await page.mouse.up();
  await key(page, "Play").click();
  expect(volumes(await pulseFrames(page, 4))).toEqual(Array(4).fill(12));

  await key(page, "Wave").click();
  expect(await heardChannels(page)).toEqual([]);
  await key(page, "Play").click();
  expect(await heardChannels(page)).toEqual(["wave"]);
});
