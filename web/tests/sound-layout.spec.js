import { test, expect } from "@playwright/test";
import { dragTo, press } from "./sound-graph.js";

const SIZES = [
  { width: 1194, height: 834 },
  { width: 1133, height: 744 },
  { width: 834, height: 1194 },
  { width: 744, height: 1133 },
];
const SPLIT_VIEW = { width: 639, height: 1024 };
const C_SHARP_4_ROW = 22;
const COIN = 1;
const DRUM = 2;
const EIGHT_WAVES = 4;
const SILENT = 12;

async function openSoundView(page, size) {
  await page.setViewportSize(size);
  await page.addInitScript(() => localStorage.setItem("fes-install-hint-dismissed", String(Date.now())));
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await page.getByRole("button", { name: "Sound", exact: true }).click();
  await expect.poll(() => page.evaluate(() => document.getElementById("sound-graph").width)).toBeGreaterThan(640);
}

async function measureLayout(page) {
  return page.evaluate(() => {
    const box = (element) => element.getBoundingClientRect().toJSON();
    const panels = [document.getElementById("sound-view"), document.getElementById("sound-controls"), document.scrollingElement];
    return {
      scrolling: panels.filter((panel) => panel.scrollHeight > panel.clientHeight || panel.scrollWidth > panel.clientWidth).map((panel) => panel.id || "page"),
      controls: [...document.querySelectorAll("#sound-view :is(button, input)")]
        .filter((control) => control.checkVisibility())
        .map((control) => ({ name: control.id || control.textContent, ...box(control) })),
      graph: box(document.getElementById("sound-graph")),
      area: box(document.getElementById("sound-graph-area")),
    };
  });
}

const isTooSmallOrBlurry = ({ x, y, width, height }) => width < 44 || height < 44 || !Number.isInteger(x) || !Number.isInteger(y);

for (const size of SIZES) {
  test(`at ${size.width}×${size.height} the Sound view fits without scrolling, with every control at least 44 px on whole pixels`, async ({ page }) => {
    await openSoundView(page, size);

    const soundEffects = await measureLayout(page);
    expect(soundEffects.scrolling).toEqual([]);
    expect(soundEffects.controls.filter(isTooSmallOrBlurry)).toEqual([]);
    expect(soundEffects.graph.right).toBeLessThanOrEqual(soundEffects.area.right);
    expect(soundEffects.graph.bottom).toBeLessThanOrEqual(soundEffects.area.bottom);

    await page.getByRole("button", { name: "Music", exact: true }).click();
    await expect(page.getByText("There is no music editor yet.")).toBeVisible();
    const music = await measureLayout(page);
    expect(music.scrolling).toEqual([]);
    expect(music.controls.map((control) => control.name)).toEqual(["Sound effects", "Music"]);
    expect(music.controls.filter(isTooSmallOrBlurry)).toEqual([]);
  });
}

const layoutBoxes = (page) =>
  page.locator("#sound-graph-area, #sound-tools, #sound-tools > *, #sound-controls, #sound-controls :is(button, input)").evaluateAll((elements) =>
    elements.map((element) => ({ id: element.id, ...element.getBoundingClientRect().toJSON() })));

for (const size of [...SIZES, SPLIT_VIEW]) {
  test(`at ${size.width}×${size.height} choosing a tool, a kind, an effect, a speed or a loop moves and resizes neither the graph nor the controls`, async ({ page }) => {
    await openSoundView(page, SIZES[0]);
    await page.setViewportSize(size);
    const boxes = await layoutBoxes(page);

    for (const [tool, setLabel] of [["Draw volume", "Set volume"], ["Erase", "Erase step"]]) {
      await page.getByRole("button", { name: tool, exact: true }).click();
      await expect(page.locator("#sound-step-set")).toHaveText(setLabel);
      expect(await layoutBoxes(page)).toEqual(boxes);
    }

    await page.getByRole("slider", { name: "Sound effect" }).fill(String(SILENT));
    for (const kind of ["Wave", "Noise", "Pulse"]) {
      await page.getByRole("button", { name: kind, exact: true }).click();
      await expect(page.getByRole("button", { name: kind, exact: true })).toHaveAttribute("aria-pressed", "true");
      expect(await layoutBoxes(page), kind).toEqual(boxes);
    }
    for (const [fader, value] of [["Speed (low is fast)", "63"], ["Loop start", "31"], ["Loop end", "32"]]) {
      await page.getByRole("slider", { name: fader, exact: true }).fill(value);
      expect(await layoutBoxes(page), fader).toEqual(boxes);
    }

    for (const [soundEffect, tone] of [[COIN, "Duty 75 %"], [EIGHT_WAVES, "Wave 7"], [DRUM, "Short noise"]]) {
      await page.getByRole("slider", { name: "Sound effect" }).fill(String(soundEffect));
      await page.getByRole("button", { name: tone, exact: true }).click();
      expect(await layoutBoxes(page), tone).toEqual(boxes);
    }
    await page.getByRole("slider", { name: "Sound effect" }).fill(String(EIGHT_WAVES));
    await page.getByRole("button", { name: "Draw wave", exact: true }).click();
    await expect(page.getByRole("slider", { name: "Notes shown" })).toBeHidden();
    expect(await layoutBoxes(page), "Draw wave").toEqual(boxes);
    await page.getByRole("button", { name: "Draw notes", exact: true }).click();
    await page.getByRole("button", { name: "Fade out", exact: true }).click();
    expect(await layoutBoxes(page)).toEqual(boxes);
    await page.getByRole("button", { name: "Arpeggio", exact: true }).click();
    await page.getByRole("slider", { name: "2nd note", exact: true }).fill("15");
    await page.getByRole("slider", { name: "3rd note", exact: true }).fill("15");
    expect(await layoutBoxes(page)).toEqual(boxes);
  });
}

test("at 600×834 the whole graph still shows, and the controls scroll instead", async ({ page }) => {
  await openSoundView(page, SIZES[0]);
  await page.setViewportSize({ width: 600, height: 834 });
  await expect.poll(async () => (await measureLayout(page)).graph.width).toBeLessThan(600);

  const { graph, area, scrolling } = await measureLayout(page);
  expect(graph.bottom).toBeLessThanOrEqual(area.bottom);
  expect(scrolling).toEqual(["sound-controls"]);
});

test("the readout shows both of its lines in full, for a silent sound effect, the longest step and a flat wave shape", async ({ page }) => {
  await openSoundView(page, SIZES[0]);
  const readout = page.locator("#sound-effect-summary");
  const hiddenHeight = () => readout.evaluate((summary) => summary.scrollHeight - summary.clientHeight);

  await page.getByRole("slider", { name: "Sound effect" }).fill("63");
  await expect(readout).toContainText("Silent");
  expect(await hiddenHeight()).toBe(0);

  await page.getByRole("button", { name: "Duty 12.5 %", exact: true }).click();
  await page.getByRole("button", { name: "Arpeggio", exact: true }).click();
  await press(page, 20, C_SHARP_4_ROW);
  await page.mouse.up();
  await expect(readout).toHaveText("Step 20: C#4, vol. 12\nDuty 12.5 %, arpeggio");
  expect(await hiddenHeight()).toBe(0);

  await page.getByRole("slider", { name: "Sound effect" }).fill(String(EIGHT_WAVES));
  await page.getByRole("button", { name: "Draw wave", exact: true }).click();
  await press(page, 0, C_SHARP_4_ROW);
  await dragTo(page, 31, C_SHARP_4_ROW);
  await page.mouse.up();
  await expect(readout).toContainText("Wave 0 makes no sound");
  expect(await hiddenHeight()).toBe(0);
});

test("the Sound effect fader says when a sound effect is silent, and only then", async ({ page }) => {
  await openSoundView(page, SIZES[0]);
  const fader = page.getByRole("slider", { name: "Sound effect" });

  await fader.fill("4");
  await expect(fader).toHaveAttribute("aria-valuetext", /^4, wave, speed \d+$/);
  await fader.fill("12");
  await expect(fader).toHaveAttribute("aria-valuetext", /^12, pulse, speed \d+, silent$/);
});
