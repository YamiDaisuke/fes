import { test, expect } from "@playwright/test";
import { typeCode } from "./code-editor.js";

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
