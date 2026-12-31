import { expect } from "@playwright/test";

export async function expectSaveStatus(page, status) {
  // WebKit does a save's file work after the service worker's and localStorage's disk syncs, which take seconds on a slow disk (#210).
  await expect(page.locator("#cart-status")).toHaveText(status, { timeout: 20_000 });
}
