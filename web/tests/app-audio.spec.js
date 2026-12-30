import { test, expect } from "@playwright/test";
import { openPaused, runFrames } from "./frames.js";

const VIEWS = ["Carts", "Code", "Art", "Map", "Game", "Help"];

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
