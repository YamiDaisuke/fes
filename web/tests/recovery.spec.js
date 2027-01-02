import { test as ephemeralTest } from "@playwright/test";
import { test, expect } from "./persistent-context.js";
import { typeCode } from "./code-editor.js";
import { savedCartEntries } from "./shelf.js";
import { answerQuestion } from "./ask.js";
import { expectSaveStatus } from "./save-status.js";

async function openBooted(page) {
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await page.getByRole("button", { name: "Code" }).click();
}

async function saveAs(page, name) {
  await page.locator("#cart-name").fill(name);
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expectSaveStatus(page, `Saved ${name}.`);
}

async function reloadUntilCartsListed(page) {
  await page.reload();
  // FES offers the copy in the same microtask run that draws the shelf.
  await expect(savedCartEntries(page)).not.toHaveCount(0);
}

test.beforeEach(async ({ page }) => {
  await page.addInitScript(() => {
    window.testCartMainLua = "-- original";
  });
});

test("unsaved code comes back after a reload when the prompt is accepted", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");
  await typeCode(page, 'error("edited")');

  await page.reload();
  expect(await answerQuestion(page, "Restore")).toBe("Restore unsaved changes to Mine?");
  await expect(page.locator(".cm-content")).toHaveText('error("edited")');
  await expect(page.locator("#cart-name")).toHaveValue("Mine");
  await expect(page.locator("#cart-status")).toHaveText("Restored unsaved changes to Mine.");
  await page.getByRole("button", { name: "Run" }).click();
  await expect(page.locator("#cart-error")).toContainText("main.lua:1: edited");
});

test("declining the prompt drops the copy", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");
  await typeCode(page, "-- edited");

  await reloadUntilCartsListed(page);
  expect(await answerQuestion(page, "Discard")).toBe("Restore unsaved changes to Mine?");
  await page.getByRole("button", { name: "Code" }).click();
  await expect(page.locator(".cm-content")).toHaveText("-- original");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();

  await reloadUntilCartsListed(page);
  await expect(page.locator("#ask")).toBeHidden();
});

test("saving removes the copy", async ({ page }) => {
  await openBooted(page);
  await typeCode(page, "-- edited");
  await saveAs(page, "Mine");

  await reloadUntilCartsListed(page);
  await expect(page.locator("#ask")).toBeHidden();
});

test("code whose saved cart can't be read is restored as a new cart", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");
  await typeCode(page, "-- edited");
  await page.evaluate(async () => {
    const [folder] = await fesStorage.listCartFolders();
    await fesStorage.writeCartFile(folder, "cart.json", "{");
  });

  await page.reload();
  await answerQuestion(page, "Restore");
  await expect(page.locator("#cart-status")).toHaveText(
    "Restored unsaved changes to Mine as a new cart: its saved cart couldn't be read or was renamed.",
  );
  await expect(page.locator(".cm-content")).toHaveText("-- edited");
  await saveAs(page, "Mine");
  expect(await page.evaluate(() => fesStorage.listCartFolders())).toHaveLength(2);
});

test("a malformed copy is removed without asking", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");
  await page.evaluate(() => fesStorage.writeRecoveryCopy("{"));

  await reloadUntilCartsListed(page);
  await expect(page.locator("#ask")).toBeHidden();
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();
});

test("a copy whose folder now holds another cart is restored as a new cart", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");
  const [mineFolder] = await page.evaluate(() => fesStorage.listCartFolders());
  await page.evaluate((folder) => {
    fesStorage.writeRecoveryCopy(JSON.stringify({ folder, name: "Other", mainLua: "-- other's edit" }));
  }, mineFolder);

  await page.reload();
  await answerQuestion(page, "Restore");
  await expect(page.locator("#cart-status")).toHaveText(
    "Restored unsaved changes to Other as a new cart: its saved cart couldn't be read or was renamed.",
  );
  await expect(page.locator("#cart-name")).toHaveValue("Other");
  await saveAs(page, "Other");
  expect(await page.evaluate(() => fesStorage.listCartFolders())).toHaveLength(2);
  expect(await page.evaluate((folder) => fesStorage.readCartFile(folder, "main.lua"), mineFolder)).toBe("-- original");
});

test("an edited cart that was never saved is restored under its name", async ({ page }) => {
  await openBooted(page);
  await typeCode(page, "-- edited demo");

  await page.reload();
  expect(await answerQuestion(page, "Restore")).toBe("Restore unsaved changes to Demo?");
  await expect(page.locator("#cart-status")).toHaveText("Restored unsaved changes to Demo.");
  await expect(page.locator(".cm-content")).toHaveText("-- edited demo");
  await saveAs(page, "Demo");
  expect(await page.evaluate(() => fesStorage.listCartFolders())).toHaveLength(1);
});

test("a restored cart that was never saved doesn't run until Game, which runs it instead of the boot cart", async ({ page }) => {
  await openBooted(page);
  await page.getByRole("button", { name: "Carts" }).click();
  await page.getByRole("button", { name: "New cart" }).click();
  await typeCode(page, 'error("top level ran", 0)');

  await page.reload();
  await answerQuestion(page, "Restore");
  await expect(page.locator("#cart-status")).toHaveText("Restored unsaved changes to New cart.");
  await expect(page.locator("body")).toHaveAttribute("data-led", "off");
  await expect(page.locator("#cart-error")).toBeEmpty();

  await page.getByRole("button", { name: "Game" }).click();
  await expect(page.locator("#cart-error")).toContainText("top level ran");
  await expect(page.locator("body")).toHaveAttribute("data-led", "error");
});

test("undoing back to the saved code removes the copy", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");
  const editor = page.locator(".cm-content");
  await editor.press("End");
  await editor.pressSequentially("x");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).not.toBeNull();

  await editor.press("Control+z");
  await expect(editor).toHaveText("-- original");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();
});

test("after a Save that was cut off, typing the saved code back keeps the copy, and Restore gives it back", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");
  await typeCode(page, "-- half saved");
  await page.evaluate(() => {
    const createWritable = FileSystemFileHandle.prototype.createWritable;
    FileSystemFileHandle.prototype.createWritable = async function (...options) {
      if (this.name === "cart.json") throw new Error("cut off");
      return createWritable.apply(this, options);
    };
  });
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expectSaveStatus(page, "Can't save: Error: cut off");

  await typeCode(page, "-- original");
  await page.reload();
  expect(await answerQuestion(page, "Restore")).toBe("Restore unsaved changes to Mine?");
  await expect(page.locator("#cart-status")).toHaveText("Restored unsaved changes to Mine.");
  await expect(page.locator(".cm-content")).toHaveText("-- original");
  await saveAs(page, "Mine");
  expect(await page.evaluate(async () => {
    const folders = await fesStorage.listCartFolders();
    return Promise.all(folders.map((folder) => fesStorage.readCartFile(folder, "main.lua")));
  })).toEqual(["-- original"]);
});

test("a copy from an older FES restores its code over the saved cart's art", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");
  const savedSprites = "1".repeat(128) + "\n" + ("0".repeat(128) + "\n").repeat(127);
  await page.evaluate(async (savedSprites) => {
    const [folder] = await fesStorage.listCartFolders();
    await fesStorage.writeCartFile(folder, "sprites.tiles", savedSprites);
    fesStorage.writeRecoveryCopy(JSON.stringify({ folder, name: "Mine", mainLua: "-- old" }));
  }, savedSprites);

  await page.reload();
  await answerQuestion(page, "Restore");
  await expect(page.locator("#cart-status")).toHaveText("Restored unsaved changes to Mine.");
  await expect(page.locator(".cm-content")).toHaveText("-- old");
  const rewritten = JSON.parse(await page.evaluate(() => fesStorage.readRecoveryCopy()));
  expect(rewritten.files["sprites.tiles"]).toBe(savedSprites);
});

test("a failed write removes the older copy and says so", async ({ page }) => {
  await page.addInitScript(() => {
    const setItem = Storage.prototype.setItem;
    Storage.prototype.setItem = function (key, value) {
      if (window.storageIsFull && key === "fes-unsaved-code") throw new DOMException("full", "QuotaExceededError");
      return setItem.call(this, key, value);
    };
  });
  await openBooted(page);
  await typeCode(page, "-- first");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).not.toBeNull();

  await page.evaluate(() => (window.storageIsFull = true));
  await typeCode(page, "-- second");
  await expect(page.locator("#cart-status")).toContainText("Can't keep a recovery copy");
  expect(await page.evaluate(() => fesStorage.readRecoveryCopy())).toBeNull();
});

ephemeralTest("a restore without saving still says why Save is unavailable", async ({ page }) => {
  await openBooted(page);
  await typeCode(page, "-- edited demo");

  await page.reload();
  await answerQuestion(page, "Restore");
  await expect(page.locator(".cm-content")).toHaveText("-- edited demo");
  await expect(page.locator("#cart-status")).toHaveText("Saving is unavailable (Private Browsing?)");
});
