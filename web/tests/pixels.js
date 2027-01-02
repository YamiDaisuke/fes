export function rgb(cssColor) {
  return cssColor.match(/\d+/g).slice(0, 3).map(Number);
}

export function canvasPixel(page, canvasId, x, y) {
  return page.evaluate(
    ([canvasId, x, y]) => [...document.getElementById(canvasId).getContext("2d").getImageData(x, y, 1, 1).data.slice(0, 3)].join(),
    [canvasId, x, y],
  );
}

export async function pixelColors(page, png) {
  return page.evaluate(async (base64) => {
    const bitmap = await createImageBitmap(await (await fetch(`data:image/png;base64,${base64}`)).blob());
    const canvas = new OffscreenCanvas(bitmap.width, bitmap.height);
    const context = canvas.getContext("2d");
    context.drawImage(bitmap, 0, 0);
    const pixels = context.getImageData(0, 0, bitmap.width, bitmap.height).data;
    const colors = new Set();
    for (let i = 0; i < pixels.length; i += 4) colors.add(`${pixels[i]},${pixels[i + 1]},${pixels[i + 2]}`);
    return [...colors];
  }, png.toString("base64"));
}

export async function tokenColor(page, token) {
  const color = await page.evaluate((token) => {
    const probe = document.createElement("span");
    probe.style.color = `var(${token})`;
    document.body.append(probe);
    const computed = getComputedStyle(probe).color;
    probe.remove();
    return computed;
  }, token);
  return rgb(color).join();
}
