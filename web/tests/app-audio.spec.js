import { test, expect } from "@playwright/test";
import { openPaused, runFrames } from "./frames.js";

const VIEWS = ["Carts", "Code", "Art", "Map", "Sound", "Game", "Help"];

test("in every view the app posts one register frame per console frame, numbered in order", async ({ page }) => {
  await page.addInitScript(() => {
    window.posts = [];
    let recordingAudio;
    Object.defineProperty(window, "fesAudio", {
      get: () => recordingAudio,
      set: (audio) => {
        recordingAudio = { ...audio, post: (frame, bytes) => window.posts.push({ frame, byteCount: bytes.length }) };
      },
    });
  });
  await openPaused(page);

  for (const [index, view] of VIEWS.entries()) {
    await page.getByRole("button", { name: view, exact: true }).click();
    await runFrames(page, 5);
    const posts = await page.evaluate(() => window.posts.splice(0));
    expect(posts, `${view} view`).toEqual([0, 1, 2, 3, 4].map((i) => ({ frame: index * 5 + i, byteCount: 56 })));
  }
});

test("the Sound key is on at first, mutes and unmutes, and stays off after a reload", async ({ page }) => {
  await page.addInitScript(() => {
    window.GainNode = class extends GainNode {
      constructor(...options) {
        super(...options);
        window.muteNode = this;
      }
    };
  });
  await openPaused(page);
  await page.getByRole("button", { name: "Game", exact: true }).click();
  const soundKey = page.getByRole("button", { name: "Sound on", exact: true });
  const gain = () => page.evaluate(() => window.muteNode?.gain.value);

  await expect(soundKey).toHaveAttribute("aria-pressed", "true");
  expect(await gain()).toBe(1);

  await soundKey.click();
  await expect(soundKey).toHaveAttribute("aria-pressed", "false");
  expect(await gain()).toBe(0);

  await soundKey.click();
  await expect(soundKey).toHaveAttribute("aria-pressed", "true");
  expect(await gain()).toBe(1);

  await soundKey.click();
  await page.reload();
  await expect(page.locator("#sound-toggle")).toHaveAttribute("aria-pressed", "false");
  expect(await gain()).toBeUndefined();
  await page.getByRole("button", { name: "Game", exact: true }).click();
  expect(await gain()).toBe(0);
});
