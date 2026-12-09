import { test, expect } from "@playwright/test";
import { tokenColor } from "./pixels.js";

const SIZES = [
  { width: 1194, height: 834 },
  { width: 1133, height: 744 },
  { width: 834, height: 1194 },
  { width: 744, height: 1133 },
];

async function openMapView(page, { width, height }) {
  await page.setViewportSize({ width, height });
  await page.addInitScript(() => localStorage.setItem("fes-install-hint-dismissed", String(Date.now())));
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await page.locator("#show-map").click();
}

function overflowingPanels(page, ids) {
  return page.evaluate((ids) => {
    const scrolls = (element) => element.scrollHeight > element.clientHeight || element.scrollWidth > element.clientWidth;
    const panels = ids.map((id) => [id, document.getElementById(id)]);
    panels.push(["page", document.scrollingElement]);
    return panels.filter(([, element]) => scrolls(element)).map(([id]) => id);
  }, ids);
}

function badControls(page, selector) {
  return page.evaluate((selector) => {
    const controls = [...document.querySelectorAll(selector)].filter((control) => control.offsetParent !== null);
    return controls
      .map((control) => ({ name: control.id || control.getAttribute("aria-label") || control.textContent.trim(), ...control.getBoundingClientRect().toJSON() }))
      .filter(({ x, y, width, height }) => width < 44 || height < 44 || !Number.isInteger(x) || !Number.isInteger(y));
  }, selector);
}

function canvasOutsideItsArea(page) {
  return page.evaluate(() => [["map-sheet", "map-sheet-area"], ["map-canvas", "map-area"]].filter(([canvasId, areaId]) => {
    const canvas = document.getElementById(canvasId).getBoundingClientRect();
    const area = document.getElementById(areaId).getBoundingClientRect();
    return canvas.left < area.left || canvas.top < area.top || canvas.right > area.right || canvas.bottom > area.bottom;
  }).map(([canvasId]) => canvasId));
}

for (const size of SIZES) {
  test(`at ${size.width}×${size.height} the Map view and its controls fit without scrolling, with every control at least 44 px on whole pixels`, async ({ page }) => {
    await openMapView(page, size);
    await expect(page.locator("body")).toHaveAttribute("data-view", "map");
    const views = page.getByRole("group", { name: "View", exact: true });
    await expect(views.getByRole("button", { pressed: true })).toHaveText("Map");
    await expect.poll(() => page.evaluate(() => document.getElementById("map-sheet").width)).toBe(401);

    expect(await overflowingPanels(page, ["map-view", "map-controls"])).toEqual([]);
    expect(await badControls(page, "#map-view button, #map-view input[type=range]")).toEqual([]);
    expect(await canvasOutsideItsArea(page)).toEqual([]);
  });
}

test("tapping a tile on the picker makes it the brush tile", async ({ page }) => {
  await openMapView(page, SIZES[1]);
  const position = await page.evaluate(() => {
    const zoom = (document.getElementById("map-sheet").width - 17) / 128;
    const center = 1 + (8 * zoom + 1) + 4 * zoom;
    return { x: center, y: center };
  });

  await page.locator("#map-sheet").click({ position });

  const tile = page.getByRole("slider", { name: "Tile" });
  await expect(tile).toHaveValue("17");
  await expect(tile).toHaveAttribute("aria-valuetext", "17, column 1, row 1");
  await expect(page.locator("#map-tile-number")).toHaveText("17");
});

test("the Front layer of the demo draws its empty cells as the transparent checker", async ({ page }) => {
  await openMapView(page, SIZES[1]);
  await page.getByRole("button", { name: "Front", exact: true }).click();
  await expect(page.getByRole("button", { name: "Front", exact: true })).toHaveAttribute("aria-pressed", "true");

  const pixel = (x, y) => page.evaluate(([x, y]) => {
    const [red, green, blue] = document.getElementById("map-canvas").getContext("2d").getImageData(x, y, 1, 1).data;
    return `${red},${green},${blue}`;
  }, [x, y]);

  expect(await pixel(1, 1)).toBe(await tokenColor(page, "--shell-light"));
  expect(await pixel(2, 1)).toBe(await tokenColor(page, "--shell-dark"));
});

test("Zoom 4 draws 32 px cells that still fit the map area", async ({ page }) => {
  await openMapView(page, SIZES[1]);
  await page.getByRole("button", { name: "Zoom 4", exact: true }).click();

  await expect.poll(() => page.evaluate(() => (document.getElementById("map-canvas").width - 1) % 33)).toBe(0);
  const fits = await page.evaluate(() => document.getElementById("map-canvas").width <= document.getElementById("map-area").clientWidth);
  expect(fits).toBe(true);
});
