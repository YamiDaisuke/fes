import { readdirSync } from "node:fs";
import { test, expect } from "@playwright/test";
import { apuRegisters, renderInWorklet } from "./synth.js";

async function reloadOffline(page, context) {
  await page.goto("/");
  await page.evaluate(() => navigator.serviceWorker.ready);
  if (await page.evaluate(() => navigator.serviceWorker.controller === null)) await page.reload();
  await expect.poll(() => page.evaluate(() => navigator.serviceWorker.controller !== null)).toBe(true);

  await context.setOffline(true);
  await page.reload();
  await expect(page.locator("#shelf-list").getByRole("button", { name: "Built-in demo" })).toBeVisible();
}

test("FES boots from the service worker cache with the network off", async ({ page, context }) => {
  await reloadOffline(page, context);

  expect(await page.evaluate(() => getComputedStyle(document.body).display)).toBe("grid");
});

test("the manual opens in Help with the network off", async ({ page, context }) => {
  await reloadOffline(page, context);
  await page.getByRole("button", { name: "Help" }).click();

  const manual = page.frameLocator("#help-frame");
  await expect(manual.getByRole("heading", { level: 1, name: "FES manual" })).toBeVisible();
  await expect(manual.locator("main")).toHaveCSS("background-color", "rgb(255, 248, 231)");
});

test("the sound check renders a tone with the network off", async ({ page, context }) => {
  await reloadOffline(page, context);
  await page.goto("/sound-check.html");

  const { afterWrite } = await renderInWorklet(page, await apuRegisters(page, [{ hz: 440, volume: 15, tone: 2 }]), 4800);

  expect(Math.max(...afterWrite)).toBe(225 / 1024);
});

test("the service worker precaches every built file", async ({ page }) => {
  const builtFiles = readdirSync("web/dist", { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => `${entry.parentPath}/${entry.name}`.replace(/^web\/dist/, "").replace(/index\.html$/, ""))
    .filter((path) => path !== "/sw.js");

  await page.goto("/");
  await page.evaluate(() => navigator.serviceWorker.ready);
  const precached = await page.evaluate(async () => {
    const [cacheName] = await caches.keys();
    const requests = await (await caches.open(cacheName)).keys();
    return requests.map((request) => new URL(request.url).pathname);
  });

  expect(precached.sort()).toEqual(builtFiles.sort());
});
