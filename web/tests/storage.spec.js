import { test as ephemeralTest } from "@playwright/test";
import { test, expect } from "./persistent-context.js";
import { typeCode } from "./code-editor.js";
import { loadCartFromShelf, openShelf, savedCartEntries, savedCartTitles, selectOnShelf } from "./shelf.js";
import { answerQuestion } from "./ask.js";

async function openBooted(page) {
  await page.goto("/");
  await expect(page.locator("#cart-name")).toHaveValue("Demo");
  await page.getByRole("button", { name: "Code" }).click();
}

async function saveAs(page, name) {
  await page.locator("#cart-name").fill(name);
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expect(page.locator("#cart-status")).toHaveText(`Saved ${name}.`);
}

async function cancelLoadAfterQuestion(page, name, question) {
  await loadCartFromShelf(page, name);
  expect(await answerQuestion(page, "Cancel")).toBe(question);
}

test("a saved cart's code runs when it is loaded on another page", async ({ context, page }) => {
  await page.addInitScript(() => {
    window.testCartMainLua = 'error("from saved cart")';
  });
  await openBooted(page);
  await saveAs(page, "Saved");
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expect(savedCartEntries(page)).toHaveCount(1);

  const secondPage = await context.newPage();
  await openBooted(secondPage);
  await loadCartFromShelf(secondPage, "Saved");
  await expect(secondPage.locator(".cm-content")).toHaveText('error("from saved cart")');
  await expect(secondPage.locator("#cart-name")).toHaveValue("Saved");
  await secondPage.getByRole("button", { name: "Run" }).click();
  await expect(secondPage.locator("#cart-error")).toContainText("main.lua:1: from saved cart");
});

test("code with a NUL character survives edit, Save, reload and load", async ({ page }) => {
  const code = 'x = "a\0b"\ny = 2\nerror("len " .. #x .. " y " .. y)';
  await page.addInitScript(() => {
    window.testCartMainLua = "";
  });
  await openBooted(page);
  await page.locator(".cm-content").focus();
  await page.keyboard.insertText(code);
  await page.getByRole("button", { name: "Run" }).click();
  await expect(page.locator("#cart-error")).toContainText("main.lua:3: len 3 y 2");

  await page.getByRole("button", { name: "Code" }).click();
  await saveAs(page, "N");
  const saved = await page.evaluate(async () => {
    const [folder] = await fesStorage.listCartFolders();
    return fesStorage.readCartFile(folder, "main.lua");
  });
  expect(saved).toBe(code);

  await openBooted(page);
  await loadCartFromShelf(page, "N");
  await expect(page.locator("#cart-status")).toHaveText("Loaded N.");
  await page.getByRole("button", { name: "Run" }).click();
  await expect(page.locator("#cart-error")).toContainText("main.lua:3: len 3 y 2");
});

test("Enter on the focused Save button saves", async ({ page }) => {
  await openBooted(page);
  await page.getByRole("button", { name: "Save", exact: true }).focus();
  await page.keyboard.press("Enter");
  await expect(page.locator("#cart-status")).toHaveText("Saved Demo.");
});

test("loading over unsaved code asks first, and cancelling keeps the edit", async ({ page }) => {
  await page.addInitScript(() => {
    window.testCartMainLua = "-- saved";
  });
  await openBooted(page);
  await saveAs(page, "Mine");
  await expect(savedCartEntries(page)).toHaveCount(1);
  const editor = page.locator(".cm-content");
  await typeCode(page, "-- edited");

  await cancelLoadAfterQuestion(page, "Mine", "Discard unsaved changes to Mine?");
  await expect(editor).toHaveText("-- edited");

  await page.getByRole("button", { name: "Edit", exact: true }).click();
  await answerQuestion(page, "Discard");
  await expect(page.locator("#cart-status")).toHaveText("Loaded Mine.");
  await expect(editor).toHaveText("-- saved");
});

test("loading over an edited boot cart asks first, even before any save on this page", async ({ context, page }) => {
  await openBooted(page);
  await saveAs(page, "Mine");

  const secondPage = await context.newPage();
  await openBooted(secondPage);
  await typeCode(secondPage, "-- my edit to the demo");
  await cancelLoadAfterQuestion(secondPage, "Mine", "Discard unsaved changes to Demo?");
  await expect(secondPage.locator(".cm-content")).toHaveText("-- my edit to the demo");
});

test("code typed while a save is running stays unsaved", async ({ page }) => {
  await page.addInitScript(() => {
    const close = FileSystemWritableFileStream.prototype.close;
    FileSystemWritableFileStream.prototype.close = async function () {
      await new Promise((resolve) => setTimeout(resolve, 300));
      return close.call(this);
    };
  });
  await openBooted(page);
  await page.locator("#cart-name").fill("Mine");
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await typeCode(page, "-- typed during the save");
  await expect(page.locator("#cart-status")).toHaveText("Saved Mine.");
  await cancelLoadAfterQuestion(page, "Mine", "Discard unsaved changes to Mine?");
});

test("a second Save tapped while the first is still writing is the one that stays saved", async ({ page }) => {
  await page.addInitScript(() => {
    window.testCartMainLua = "-- saved twice";
    const createWritable = FileSystemFileHandle.prototype.createWritable;
    FileSystemFileHandle.prototype.createWritable = async function (...options) {
      if (this.name !== "cart.json" || "firstCartJSONWritten" in window) return createWritable.apply(this, options);
      window.firstCartJSONWritten = false;
      await new Promise((resolve) => setTimeout(resolve, 500));
      const writable = await createWritable.apply(this, options);
      const close = writable.close.bind(writable);
      writable.close = async () => {
        await close();
        window.firstCartJSONWritten = true;
      };
      return writable;
    };
  });
  await openBooted(page);
  const save = page.getByRole("button", { name: "Save", exact: true });
  await page.locator("#cart-name").fill("First");
  await save.click();
  await page.locator("#cart-name").fill("Second");
  await save.click();
  await page.waitForFunction(() => window.firstCartJSONWritten);
  await expect(page.locator("#cart-status")).toHaveText("Saved Second.");
  await expect(savedCartTitles(page)).toHaveText(["Second"]);

  await openBooted(page);
  await expect(savedCartTitles(page)).toHaveText(["Second"]);
  await loadCartFromShelf(page, "Second");
  await expect(page.locator("#cart-status")).toHaveText("Loaded Second.");
  await expect(page.locator("#cart-name")).toHaveValue("Second");
  await expect(page.locator(".cm-content")).toHaveText("-- saved twice");
});

test("a cart tapped while a save is running loads after the save, without asking about unsaved changes", async ({ page }) => {
  await page.addInitScript(() => {
    const close = FileSystemWritableFileStream.prototype.close;
    FileSystemWritableFileStream.prototype.close = async function () {
      await new Promise((resolve) => setTimeout(resolve, 300));
      return close.call(this);
    };
  });
  await openBooted(page);
  await saveAs(page, "Other");
  await openBooted(page);
  await typeCode(page, "-- mine");
  await page.locator("#cart-name").fill("Mine");

  await page.getByRole("button", { name: "Save", exact: true }).click();
  await loadCartFromShelf(page, "Other");
  await expect(page.locator("#cart-status")).toHaveText("Loaded Other.");
  await expect(page.locator("#cart-name")).toHaveValue("Other");

  await loadCartFromShelf(page, "Mine");
  await expect(page.locator("#cart-status")).toHaveText("Loaded Mine.");
  await expect(page.locator(".cm-content")).toHaveText("-- mine");
  await expect(page.locator("#ask")).toBeHidden();
});

test("Save still saves when the request for persistent storage never answers", async ({ page }) => {
  await page.addInitScript(() => {
    navigator.storage.persist = () => new Promise(() => {});
  });
  await openBooted(page);
  await saveAs(page, "Hang");
  await expect(savedCartTitles(page)).toHaveText(["Hang"]);
});

test("a cart whose cart.json can't be read is listed as damaged, and selecting it says it can only be deleted", async ({ page }) => {
  await openBooted(page);
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expect(page.locator("#cart-status")).toHaveText("Saved Demo.");
  await page.evaluate(async () => {
    const [folder] = await fesStorage.listCartFolders();
    await fesStorage.writeCartFile(folder, "cart.json", "{");
  });
  await openBooted(page);

  await openShelf(page);
  await selectOnShelf(page, "Damaged cart");
  await expect(page.locator("#cart-status")).toHaveText(
    "This cart's cart.json is missing or can't be read, so it can only be deleted.",
  );
  await expect(page.getByRole("button", { name: "Edit", exact: true })).toBeDisabled();
});

test("a saved cart whose files each start with a byte order mark is listed by name and loads", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Marked");
  const cartJSONAsRead = await page.evaluate(async () => {
    const [folder] = await fesStorage.listCartFolders();
    const carts = await (await navigator.storage.getDirectory()).getDirectoryHandle("carts");
    for await (const name of (await carts.getDirectoryHandle(folder)).keys()) {
      await fesStorage.writeCartFile(folder, name, "\uFEFF" + (await fesStorage.readCartFile(folder, name)));
    }
    return fesStorage.readCartFile(folder, "cart.json");
  });
  expect(cartJSONAsRead.startsWith("\uFEFF")).toBe(true);
  await openBooted(page);

  await loadCartFromShelf(page, "Marked");
  await expect(page.locator("#cart-status")).toHaveText("Loaded Marked.");
});

test("an empty name is refused and nothing is saved", async ({ page }) => {
  await openBooted(page);
  await page.locator("#cart-name").fill("  ");
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expect(page.locator("#cart-status")).toHaveText("Can't save: the name is empty");
  await page.reload();
  await expect(page.locator("#cart-status")).toBeEmpty();
  await expect(savedCartEntries(page)).toHaveCount(0);
});

test("loading a cart with a damaged map names the file and line and keeps the current cart", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Room");
  await page.evaluate(async () => {
    const [folder] = await fesStorage.listCartFolders();
    const map = await fesStorage.readCartFile(folder, "back.map");
    await fesStorage.writeCartFile(folder, "back.map", map.split("\n").slice(0, 31).join("\n") + "\n");
  });
  await page.locator("#cart-name").fill("Renamed but unsaved");

  await loadCartFromShelf(page, "Room");
  await expect(page.locator("#cart-status")).toHaveText("Can't load: back.map: 31 rows; a layer is 32, 64 or 128 cells high");
  await expect(page.locator("#cart-name")).toHaveValue("Renamed but unsaved");
});

test("a format 1 cart in storage loads with the default main palette and its map as the back layer, and saves as format 6 with silent sounds and without map.map", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Old");
  await page.evaluate(async () => {
    const [folder] = await fesStorage.listCartFolders();
    await fesStorage.writeCartFile(folder, "cart.json", '{"format": 1, "name": "Old"}');
    const oldMapRow = (first) => [first, ...Array(31).fill("000")].join(" ") + "\n";
    await fesStorage.writeCartFile(folder, "map.map", oldMapRow("013") + oldMapRow("000").repeat(31));
    const carts = await (await navigator.storage.getDirectory()).getDirectoryHandle("carts");
    const cartFolder = await carts.getDirectoryHandle(folder);
    for (const name of ["main-palette.hex", "back.map", "front.map", "window.map", "sounds.sfx", "waves.hex", "music.song"]) await cartFolder.removeEntry(name);
  });
  await openBooted(page);

  await loadCartFromShelf(page, "Old");
  await expect(page.locator("#cart-status")).toHaveText("Loaded Old.");
  await saveAs(page, "Old");
  const saved = await page.evaluate(async () => {
    const [folder] = await fesStorage.listCartFolders();
    return {
      cartJSON: await fesStorage.readCartFile(folder, "cart.json"),
      mainPalette: await fesStorage.readCartFile(folder, "main-palette.hex"),
      backMap: await fesStorage.readCartFile(folder, "back.map"),
      files: await fesStorage.listCartFiles(folder),
    };
  });
  expect(saved.cartJSON).toContain('"format" : 6');
  expect(saved.backMap).toMatch(/^0130 /);
  expect(saved.files).not.toContain("map.map");
  const colors = saved.mainPalette.trimEnd().split("\n");
  expect(colors).toHaveLength(64);
  expect(colors.slice(0, 2)).toEqual(["000000", "4d30bf"]);
});

function writeIntoSavedCart(page, files) {
  return page.evaluate(async (files) => {
    const [folder] = await fesStorage.listCartFolders();
    for (const [name, text] of Object.entries(files)) await fesStorage.writeCartFile(folder, name, text);
  }, files);
}

test("Save removes a code file the cart no longer has from its folder and leaves other files", async ({ page }) => {
  await openBooted(page);
  await saveAs(page, "Demo");
  await writeIntoSavedCart(page, { "old.lua": "return 1\n", "notes.txt": "mine" });

  await saveAs(page, "Demo");
  const listFolder = () =>
    page.evaluate(async () => {
      const [folder] = await fesStorage.listCartFolders();
      return (await fesStorage.listCartFiles(folder)).sort();
    });
  await expect.poll(listFolder).toEqual(["back.map", "background.tiles", "cart.json", "front.map", "main-palette.hex", "main.lua", "music.song", "notes.txt", "palettes.pal", "sounds.sfx", "sprites.tiles", "waves.hex", "window.map"]);
});

test("a code file that can't be removed stops the save before anything is written", async ({ page }) => {
  await page.addInitScript(() => {
    FileSystemDirectoryHandle.prototype.removeEntry = () => Promise.reject(new Error("removal refused"));
  });
  await openBooted(page);
  await saveAs(page, "Demo");
  await writeIntoSavedCart(page, { "old.lua": "return 1\n" });
  const readSaved = () =>
    page.evaluate(async () => {
      const [folder] = await fesStorage.listCartFolders();
      return Promise.all(["cart.json", "main.lua"].map((name) => fesStorage.readCartFile(folder, name)));
    });
  const earlierSave = await readSaved();

  await typeCode(page, "x = 1");
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await expect(page.locator("#cart-status")).toHaveText(/^Can't save: can't remove old\.lua, which the cart no longer has: /);
  expect(await readSaved()).toEqual(earlierSave);
  await cancelLoadAfterQuestion(page, "Demo", "Discard unsaved changes to Demo?");
});

ephemeralTest("without OPFS saving is unavailable and the console still boots cleanly", async ({ page }) => {
  const errors = [];
  page.on("console", (message) => {
    if (message.type() === "error") errors.push(message.text());
  });
  page.on("pageerror", (error) => errors.push(error.message));

  await page.goto("/");

  await expect(page.locator("#shelf-list").getByRole("button", { name: "Built-in demo" })).toBeVisible();
  await page.getByRole("button", { name: "Code" }).click();
  await expect(page.locator("#cart-status")).toHaveText("Saving is unavailable (Private Browsing?)");
  await expect(page.getByRole("button", { name: "Save", exact: true })).toBeDisabled();
  expect(errors).toEqual([]);
});
