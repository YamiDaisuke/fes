import { test, expect } from "@playwright/test";
import { test as persistentTest } from "./persistent-context.js";
import { typeCode } from "./code-editor.js";
import { loadCartFromShelf } from "./shelf.js";
import { answerQuestion } from "./ask.js";

async function openMapView(page) {
  await page.setViewportSize({ width: 1133, height: 744 });
  await page.addInitScript(() => localStorage.setItem("fes-install-hint-dismissed", String(Date.now())));
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await page.locator("#show-map").click();
}

function sheetTileColors(page, tile) {
  return page.evaluate((tile) => {
    const sheet = document.getElementById("map-sheet").getContext("2d");
    const column = tile % 16;
    const row = Math.floor(tile / 16);
    const rows = [];
    for (let y = 0; y < 8; y++) {
      const colors = [];
      for (let x = 0; x < 8; x++) {
        colors.push(sheet.getImageData(1 + column * 25 + 3 * x + 1, 1 + row * 25 + 3 * y + 1, 1, 1).data.slice(0, 3).join());
      }
      rows.push(colors);
    }
    return rows;
  }, tile);
}

function screenColors(page, left, top) {
  return page.evaluate(([left, top]) => {
    const pixels = document.getElementById("screen").getContext("2d").getImageData(left, top, 8, 8).data;
    const rows = [];
    for (let y = 0; y < 8; y++) {
      const colors = [];
      for (let x = 0; x < 8; x++) colors.push(pixels.slice((y * 8 + x) * 4, (y * 8 + x) * 4 + 3).join());
      rows.push(colors);
    }
    return rows;
  }, [left, top]);
}

test("a cell painted with the Pencil shows in the game with the brush's palette and flip", async ({ page }) => {
  await openMapView(page);
  await page.getByRole("button", { name: "Code" }).click();
  await typeCode(page, "camera()");
  await page.locator("#show-map").click();

  const asymmetricDemoTile = 1;
  await page.getByRole("button", { name: "Pencil" }).click();
  await page.getByRole("slider", { name: "Tile" }).fill(String(asymmetricDemoTile));
  const tileInPalette0 = await sheetTileColors(page, asymmetricDemoTile);
  await page.getByRole("button", { name: "Palette 3" }).click();
  await page.getByRole("button", { name: "Flip horizontally" }).click();
  await expect(page.getByRole("button", { name: "Palette 3" })).toHaveAttribute("aria-pressed", "true");
  await expect(page.getByRole("button", { name: "Flip horizontally" })).toHaveAttribute("aria-pressed", "true");
  await expect.poll(() => sheetTileColors(page, asymmetricDemoTile)).not.toEqual(tileInPalette0);
  const tile = await sheetTileColors(page, asymmetricDemoTile);
  const mirrored = tile.map((row) => [...row].reverse());
  expect(mirrored).not.toEqual(tile);

  await page.locator("#map-canvas").click({ position: { x: 1 + 2 * 17 + 8, y: 1 + 17 + 8 } });
  await page.getByRole("button", { name: "Run" }).click();

  await expect.poll(() => screenColors(page, 16, 8)).toEqual(mirrored);
});

async function tapCell(page, column, row) {
  await page.locator("#map-canvas").click({ position: { x: 1 + column * 17 + 8, y: 1 + row * 17 + 8 } });
}

async function paintTile(page, tile, column, row) {
  await page.getByRole("button", { name: "Pencil" }).click();
  await page.getByRole("slider", { name: "Tile" }).fill(String(tile));
  await tapCell(page, column, row);
}

async function cellText(page, column, row) {
  await page.getByRole("slider", { name: "Cell row" }).fill(String(row));
  const cellColumn = page.getByRole("slider", { name: "Cell column" });
  await cellColumn.fill(String(column));
  return cellColumn.getAttribute("aria-valuetext");
}

function pixelsInsideCursorRing(page, column, row) {
  return page.evaluate(([left, top]) => {
    return document.getElementById("map-canvas").getContext("2d").getImageData(left, top, 8, 8).data.join();
  }, [1 + column * 17 + 4, 1 + row * 17 + 4]);
}

test("Paint cell from the keyboard paints the brush at the cursor", async ({ page }) => {
  await openMapView(page);
  await page.getByRole("button", { name: "Pencil" }).click();
  await page.getByRole("slider", { name: "Tile" }).fill("17");

  await page.getByRole("slider", { name: "Cell column" }).focus();
  for (let i = 0; i < 3; i++) await page.keyboard.press("ArrowRight");
  await page.keyboard.press("Tab");
  for (let i = 0; i < 2; i++) await page.keyboard.press("ArrowRight");
  await page.keyboard.press("Tab");
  await expect(page.getByRole("button", { name: "Paint cell" })).toBeFocused();
  await page.keyboard.press("Enter");

  await expect(page.getByRole("slider", { name: "Cell column" })).toHaveAttribute("aria-valuetext", "3, tile 17");
});

test("the Picker copies a cell's tile, palette and flips into the brush and returns to the Pencil", async ({ page }) => {
  await openMapView(page);
  await page.getByRole("button", { name: "Palette 5" }).click();
  await page.getByRole("button", { name: "Flip vertically" }).click();
  await paintTile(page, 17, 2, 1);
  await page.getByRole("slider", { name: "Tile" }).fill("0");
  await page.getByRole("button", { name: "Palette 0" }).click();
  await page.getByRole("button", { name: "Flip vertically" }).click();
  await expect(page.getByRole("button", { name: "Flip vertically" })).toHaveAttribute("aria-pressed", "false");

  await page.getByRole("button", { name: "Picker" }).click();
  await tapCell(page, 2, 1);

  await expect(page.getByRole("button", { name: "Pencil" })).toHaveAttribute("aria-pressed", "true");
  await expect(page.getByRole("slider", { name: "Tile" })).toHaveValue("17");
  await expect(page.getByRole("button", { name: "Palette 5" })).toHaveAttribute("aria-pressed", "true");
  await expect(page.getByRole("button", { name: "Flip vertically" })).toHaveAttribute("aria-pressed", "true");
});

test("Erase cell empties a Front cell back to the transparent checker", async ({ page }) => {
  await openMapView(page);
  await page.getByRole("button", { name: "Front", exact: true }).click();
  await expect(page.getByRole("button", { name: "Front", exact: true })).toHaveAttribute("aria-pressed", "true");
  const emptyCell = await pixelsInsideCursorRing(page, 0, 0);
  await paintTile(page, 1, 0, 0);
  await expect.poll(() => pixelsInsideCursorRing(page, 0, 0)).not.toBe(emptyCell);

  await page.getByRole("button", { name: "Eraser" }).click();
  await page.getByRole("button", { name: "Erase cell" }).click();

  await expect.poll(() => pixelsInsideCursorRing(page, 0, 0)).toBe(emptyCell);
});

test("Undo takes back the second of two map strokes and Redo brings it back", async ({ page }) => {
  await openMapView(page);
  const status = page.locator("#cart-status");
  const firstCellBefore = await cellText(page, 2, 1);
  const secondCellBefore = await cellText(page, 4, 1);
  await paintTile(page, 17, 2, 1);
  await paintTile(page, 18, 4, 1);

  await page.getByRole("button", { name: "Undo back stroke" }).click();
  await expect(status).toHaveText("Undid back stroke.");
  expect(await cellText(page, 4, 1)).toBe(secondCellBefore);
  expect(await cellText(page, 2, 1)).toBe("2, tile 17");

  await page.getByRole("button", { name: "Redo back stroke" }).click();
  expect(await cellText(page, 4, 1)).toBe("4, tile 18");
  expect(await cellText(page, 2, 1)).toBe("2, tile 17");

  await page.keyboard.press("Meta+z");
  await page.keyboard.press("Meta+z");
  expect(await cellText(page, 2, 1)).toBe(firstCellBefore);
  await expect(page.getByRole("button", { name: "Undo", exact: true })).toHaveAttribute("aria-disabled", "true");
});

test("Undo in Map takes back a map stroke and leaves a later Art edit", async ({ page }) => {
  await openMapView(page);
  const cellBefore = await cellText(page, 2, 1);
  await paintTile(page, 17, 2, 1);
  const blankTile = await sheetTileColors(page, 2);

  await page.locator("#show-art").click();
  await page.getByRole("button", { name: "Background" }).click();
  await page.locator("#art-tile").fill("2");
  await page.getByRole("button", { name: "Color 3" }).click();
  await page.getByRole("button", { name: "Paint pixel" }).click();
  await page.locator("#show-map").click();
  const paintedTile = await sheetTileColors(page, 2);
  expect(paintedTile).not.toEqual(blankTile);

  await page.getByRole("button", { name: "Undo back stroke" }).click();
  expect(await cellText(page, 2, 1)).toBe(cellBefore);
  expect(await sheetTileColors(page, 2)).toEqual(paintedTile);
  await expect(page.getByRole("button", { name: "Undo", exact: true })).toHaveAttribute("aria-disabled", "true");

  await page.locator("#show-art").click();
  await expect(page.getByRole("button", { name: "Undo pixel" })).toHaveAttribute("aria-disabled", "false");
});

persistentTest.describe("painted cells", () => {
  persistentTest.beforeEach(async ({ page }) => {
    await openMapView(page);
    await paintTile(page, 17, 2, 1);
  });

  persistentTest("survive Save, a reload and Load", async ({ page }) => {
    await page.getByRole("button", { name: "Code" }).click();
    await page.locator("#cart-name").fill("Painted");
    await page.getByRole("button", { name: "Save", exact: true }).click();
    await expect(page.locator("#cart-status")).toHaveText("Saved Painted.");

    await page.reload();
    await expect(page.locator("#cart-name")).toHaveValue("Demo");
    await loadCartFromShelf(page, "Painted");
    await expect(page.locator("#cart-status")).toHaveText("Loaded Painted.");
    await page.locator("#show-map").click();

    expect(await cellText(page, 2, 1)).toBe("2, tile 17");
  });

  persistentTest("survive a reload through the recovery copy", async ({ page }) => {
    await page.reload();
    expect(await answerQuestion(page, "Restore")).toBe("Restore unsaved changes to Demo?");
    await page.locator("#show-map").click();

    expect(await cellText(page, 2, 1)).toBe("2, tile 17");
  });

  persistentTest("leave no map history after their cart is opened", async ({ page }) => {
    await expect(page.getByRole("button", { name: "Undo back stroke" })).toHaveAttribute("aria-disabled", "false");
    await page.getByRole("button", { name: "Code" }).click();
    await page.locator("#cart-name").fill("Painted");
    await page.getByRole("button", { name: "Save", exact: true }).click();
    await expect(page.locator("#cart-status")).toHaveText("Saved Painted.");

    await loadCartFromShelf(page, "Painted");
    await expect(page.locator("#cart-status")).toHaveText("Loaded Painted.");
    await page.locator("#show-map").click();

    await expect(page.getByRole("button", { name: "Undo", exact: true })).toHaveAttribute("aria-disabled", "true");
  });
});
