import { test, expect } from "@playwright/test";

const SIZES = [
  { width: 1194, height: 834 },
  { width: 1133, height: 744 },
  { width: 834, height: 1194 },
  { width: 744, height: 1133 },
];

async function openSoundView(page, size) {
  await page.setViewportSize(size);
  await page.addInitScript(() => localStorage.setItem("fes-install-hint-dismissed", String(Date.now())));
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await page.getByRole("button", { name: "Sound", exact: true }).click();
  await expect.poll(() => page.evaluate(() => document.getElementById("sound-graph").width)).toBeGreaterThan(640);
}

for (const size of SIZES) {
  test(`at ${size.width}×${size.height} the Sound view fits without scrolling, with every control at least 44 px on whole pixels`, async ({ page }) => {
    await openSoundView(page, size);

    const layout = await page.evaluate(() => {
      const box = (element) => element.getBoundingClientRect().toJSON();
      const panels = [document.getElementById("sound-view"), document.getElementById("sound-controls"), document.scrollingElement];
      return {
        scrolling: panels.filter((panel) => panel.scrollHeight > panel.clientHeight || panel.scrollWidth > panel.clientWidth).map((panel) => panel.id || "page"),
        badControls: [...document.querySelectorAll("#sound-view input")]
          .map((control) => ({ name: control.id, ...box(control) }))
          .filter(({ x, y, width, height }) => width < 44 || height < 44 || !Number.isInteger(x) || !Number.isInteger(y)),
        graph: box(document.getElementById("sound-graph")),
        area: box(document.getElementById("sound-graph-area")),
      };
    });

    expect(layout.scrolling).toEqual([]);
    expect(layout.badControls).toEqual([]);
    expect(layout.graph.right).toBeLessThanOrEqual(layout.area.right);
    expect(layout.graph.bottom).toBeLessThanOrEqual(layout.area.bottom);
  });
}

test("the readout shows both of its lines in full, for a sound effect with notes and a silent one", async ({ page }) => {
  await openSoundView(page, SIZES[0]);
  const readout = page.locator("#sound-effect-summary");
  const hiddenHeight = () => readout.evaluate((summary) => summary.scrollHeight - summary.clientHeight);

  await expect(readout).toContainText("Lower speed is faster");
  expect(await hiddenHeight()).toBe(0);

  await page.getByRole("slider", { name: "Sound effect" }).fill("63");
  await expect(readout).toContainText("Silent");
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
