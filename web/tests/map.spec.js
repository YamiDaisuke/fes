import { test, expect } from "@playwright/test";
import { test as persistentTest } from "./persistent-context.js";
import { tokenColor } from "./pixels.js";
import { storedZip } from "./stored-zip.js";
import { loadCartFromShelf } from "./shelf.js";
import { expectSaveStatus } from "./save-status.js";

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

function mapPixel(page, x, y) {
  return page.evaluate(([x, y]) => {
    const [red, green, blue] = document.getElementById("map-canvas").getContext("2d").getImageData(x, y, 1, 1).data;
    return `${red},${green},${blue}`;
  }, [x, y]);
}

for (const size of SIZES) {
  test(`at ${size.width}×${size.height} the Map view and its controls fit without scrolling, with every control at least 44 px on whole pixels`, async ({ page }) => {
    await openMapView(page, size);
    await expect(page.locator("body")).toHaveAttribute("data-view", "map");
    const views = page.getByRole("group", { name: "View", exact: true });
    await expect(views.getByRole("button", { pressed: true })).toHaveText("Map");
    await expect.poll(() => page.evaluate(() => document.getElementById("map-sheet").width)).toBe(401);

    expect(await overflowingPanels(page, ["map-view", "map-tools", "map-controls"])).toEqual([]);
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

  expect(await mapPixel(page, 1, 1)).toBe(await tokenColor(page, "--shell-light"));
  expect(await mapPixel(page, 2, 1)).toBe(await tokenColor(page, "--shell-dark"));
});

test("Layers shows the demo's Back through the Front's empty cells, and does nothing with Back selected", async ({ page }) => {
  await openMapView(page, SIZES[1]);
  const layers = page.getByRole("button", { name: "Layers", exact: true });
  await expect(layers).toHaveAttribute("aria-disabled", "true");
  await layers.click({ force: true });
  await expect(layers).toHaveAttribute("aria-pressed", "false");
  const back = [await mapPixel(page, 1, 1), await mapPixel(page, 2, 1)];

  await page.getByRole("button", { name: "Front", exact: true }).click();
  expect(await mapPixel(page, 1, 1)).toBe(await tokenColor(page, "--shell-light"));
  expect(await mapPixel(page, 2, 1)).toBe(await tokenColor(page, "--shell-dark"));

  await layers.click();
  await expect(layers).toHaveAttribute("aria-pressed", "true");
  expect([await mapPixel(page, 1, 1), await mapPixel(page, 2, 1)]).toEqual(back);
});

test("Zoom 4 draws 32 px cells that still fit the map area", async ({ page }) => {
  await openMapView(page, SIZES[1]);
  await page.getByRole("button", { name: "Zoom 4", exact: true }).click();

  await expect.poll(() => page.evaluate(() => (document.getElementById("map-canvas").width - 1) % 33)).toBe(0);
  const fits = await page.evaluate(() => document.getElementById("map-canvas").width <= document.getElementById("map-area").clientWidth);
  expect(fits).toBe(true);
});

const zoom4CellStep = 33;

async function openWideMapAtZoom4(page) {
  await page.addInitScript(() => localStorage.setItem("fes-install-hint-dismissed", String(Date.now())));
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await page.getByRole("button", { name: "Code" }).click();
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expectSaveStatus(page, "Saved Demo.");
  const demoFiles = await page.evaluate(async () => {
    const [folder] = await fesStorage.listCartFolders();
    const names = await fesStorage.listCartFiles(folder);
    return Object.fromEntries(await Promise.all(names.map(async (name) => [name, await fesStorage.readCartFile(folder, name)])));
  });
  const paletteByColumn = Array.from({ length: 64 }, (_, column) => `00${column % 8}0`).join(" ");
  const backMap = `${Array(32).fill(paletteByColumn).join("\n")}\n`;
  await page.locator("#cart-import-file").setInputFiles({
    name: "wide.fes",
    mimeType: "application/zip",
    buffer: storedZip({ ...demoFiles, "cart.json": '{"format": 6, "name": "Wide map"}', "back.map": backMap }),
  });
  await expectSaveStatus(page, "Imported Wide map as a new cart.");
  await loadCartFromShelf(page, "Wide map");
  await expect(page.locator("#cart-status")).toHaveText("Loaded Wide map.");
  await page.locator("#show-map").click();
  await page.getByRole("button", { name: "Zoom 4", exact: true }).click();
  await expect.poll(() => page.evaluate(() => (document.getElementById("map-canvas").width - 1) % 33)).toBe(0);
}

function areaColumnPixels(page, column) {
  return page.evaluate(([left, side]) => {
    return document.getElementById("map-canvas").getContext("2d").getImageData(left, 1, side, side).data.join();
  }, [1 + column * zoom4CellStep, zoom4CellStep - 1]);
}

function areaPixel(page, x, y) {
  return page.evaluate(([x, y]) => {
    const [red, green, blue] = document.getElementById("map-canvas").getContext("2d").getImageData(x, y, 1, 1).data;
    return `${red},${green},${blue}`;
  }, [x, y]);
}

async function dragOnMap(page, fromColumn, toColumn) {
  const box = await page.locator("#map-canvas").boundingBox();
  const middle = (column) => box.x + 1 + column * zoom4CellStep + 16;
  await page.mouse.move(middle(fromColumn), box.y + 17);
  await page.mouse.down();
  await page.mouse.move(middle(toColumn), box.y + 17, { steps: 4 });
  await page.mouse.up();
}

persistentTest("dragging the map keeps the grabbed cell under the pointer", async ({ page }) => {
  await openWideMapAtZoom4(page);
  const shownInColumn5 = await areaColumnPixels(page, 5);
  expect(await areaColumnPixels(page, 3)).not.toBe(shownInColumn5);

  await dragOnMap(page, 5, 3);

  await expect.poll(() => areaColumnPixels(page, 3)).toBe(shownInColumn5);
});

persistentTest("the Cell column fader moves a ringed cursor and the view follows it to the last column", async ({ page }) => {
  await openWideMapAtZoom4(page);
  const lastShownColumn = await page.evaluate((step) => Math.floor((document.getElementById("map-canvas").width - 1) / step) - 1, zoom4CellStep);
  const cellColumn = page.getByRole("slider", { name: "Cell column" });

  await cellColumn.focus();
  await page.keyboard.press("End");

  await expect(cellColumn).toHaveAttribute("aria-valuetext", "63, tile 0");
  const insideRingTop = [1 + lastShownColumn * zoom4CellStep + 16, 1];
  await expect.poll(() => areaPixel(page, ...insideRingTop)).toBe(await tokenColor(page, "--butter"));
});

persistentTest("dragging past the right edge stops at the map's last column, and a narrower layer pulls the view inside", async ({ page }) => {
  await openWideMapAtZoom4(page);
  for (let drag = 0; drag < 4; drag++) await dragOnMap(page, 15, 0);
  const rightmostColumnMiddle = () => page.evaluate(() => document.getElementById("map-canvas").width - 17);
  const ink = await tokenColor(page, "--ink");
  expect(await areaPixel(page, await rightmostColumnMiddle(), 17)).not.toBe(ink);

  await page.getByRole("button", { name: "Front", exact: true }).click();

  await expect(page.getByRole("button", { name: "Front", exact: true })).toHaveAttribute("aria-pressed", "true");
  expect(await areaPixel(page, await rightmostColumnMiddle(), 17)).not.toBe(ink);
});
