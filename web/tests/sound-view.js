import { expect } from "@playwright/test";
import { openPaused, runFrames } from "./frames.js";
import { expectSaveStatus } from "./save-status.js";

export const SILENT = 12;

export const fader = (page, name) => page.getByRole("slider", { name, exact: true });
export const key = (page, name) => page.getByRole("button", { name, exact: true });

export async function showSound(page, number = SILENT) {
  await page.locator("#show-sound").click();
  await page.getByRole("slider", { name: "Sound effect" }).fill(String(number));
}

export async function openSoundView(page, number) {
  await page.addInitScript(() => localStorage.setItem("fes-install-hint-dismissed", String(Date.now())));
  await page.setViewportSize({ width: 1133, height: 744 });
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await showSound(page, number);
}

export async function unsavedFields(page, number = SILENT) {
  const copy = JSON.parse(await page.evaluate(() => fesStorage.readRecoveryCopy()));
  return copy.files["sounds.sfx"].split("\n")[number].split(" ");
}

export const unsavedSteps = async (page, number) => (await unsavedFields(page, number)).slice(4);

export async function saveCutOffAfterSoundEffects(page) {
  await page.evaluate(() => {
    const createWritable = FileSystemFileHandle.prototype.createWritable;
    let isCutOff = false;
    FileSystemFileHandle.prototype.createWritable = async function (...options) {
      if (isCutOff) throw new Error("cut off");
      isCutOff = this.name === "sounds.sfx";
      return createWritable.apply(this, options);
    };
  });
  await key(page, "Save").click();
  await expectSaveStatus(page, "Can't save: Error: cut off");
}

export async function openRecordingSound(page) {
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

export async function pulseFrames(page, count) {
  await page.evaluate(() => window.soundFrames.splice(0));
  await runFrames(page, count);
  return page.evaluate(() => window.soundFrames.map((frame) => ({ pitch: frame.slice(0, 4).join(), volume: frame[4] })));
}

export async function heardChannels(page) {
  await pulseFrames(page, 4);
  return page.evaluate(() => {
    const volumeOf = (frame, channel) => frame[channel * 6 + 4];
    return ["pulse 0", "pulse 1", "wave", "noise"].filter((_, channel) => window.soundFrames.some((frame) => volumeOf(frame, channel) > 0));
  });
}
