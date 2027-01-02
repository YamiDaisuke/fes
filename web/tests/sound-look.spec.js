import { test, expect } from "@playwright/test";
import { canvasPixel, pixelColors, rgb, tokenColor } from "./pixels.js";

const TONE_TOKENS = ["--mint", "--sky", "--pink", "--coral", "--butter", "--shell", "--mint-dark", "--sky-dark"];
const STEPS_PER_TONE = 4;

test.beforeEach(async ({ page }) => {
  await page.addInitScript(() => localStorage.setItem("fes-install-hint-dismissed", String(Date.now())));
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await page.getByRole("button", { name: "Sound", exact: true }).click();
});

test("the graph draws its eight tones, background and lines in the look's token colours", async ({ page }) => {
  await page.getByRole("slider", { name: "Sound effect" }).fill("4");
  await expect(page.locator("#sound-effect-summary")).toContainText("Wave");
  const { width, height } = await page.evaluate(() => {
    const { width, height } = document.getElementById("sound-graph");
    return { width, height };
  });
  const columnWidth = (width - 1) / 32;
  const bottomOfVolumeBars = height - 2;
  const lineLeftOf = (step) => canvasPixel(page, "sound-graph", step * columnWidth, bottomOfVolumeBars);
  const volumeBarOf = (step) => canvasPixel(page, "sound-graph", step * columnWidth + 1, bottomOfVolumeBars);

  for (const [tone, token] of TONE_TOKENS.entries()) {
    expect(await volumeBarOf(tone * STEPS_PER_TONE), `tone ${tone} is ${token}`).toBe(await tokenColor(page, token));
  }
  const silentStep = 3;
  expect(await volumeBarOf(silentStep), "background").toBe(await tokenColor(page, "--screen-off"));
  expect(await lineLeftOf(silentStep), "thin line").toBe(await tokenColor(page, "--well"));
  expect(await lineLeftOf(0), "beat line").toBe(await tokenColor(page, "--shell-deep"));
});

test("each tone key carries the colour its notes have on the graph", async ({ page }) => {
  const graphColors = await Promise.all(TONE_TOKENS.map((token) => tokenColor(page, token)));
  const pulseBarColors = await page.locator("[data-tones='pulse'] [data-tone]").evaluateAll((keys) =>
    keys.map((key) => getComputedStyle(key, "::before").backgroundColor));
  const lowestLevelColors = await page.locator("[data-tones='wave'] [data-tone] canvas").evaluateAll((pictures) =>
    pictures.map((picture) => [...picture.getContext("2d").getImageData(0, 15, 1, 1).data.slice(0, 3)].join()));

  expect(pulseBarColors.map((color) => rgb(color).join())).toEqual(graphColors.slice(0, 4));
  expect(lowestLevelColors).toEqual(graphColors);
});

test("the graph draws its effect marks and its loop in the look's token colours", async ({ page }) => {
  await page.getByRole("slider", { name: "Sound effect" }).fill("11");
  await expect(page.locator("#sound-effect-summary")).toContainText("Long noise, fade out");

  const colors = new Set(await pixelColors(page, await page.locator("#sound-graph").screenshot()));

  expect([...colors]).toContain(await tokenColor(page, "--shell-light"));
  expect([...colors]).toContain(await tokenColor(page, "--mint-dark"));
});
