export function graphMeasures(page) {
  return page.evaluate(() => {
    const graph = document.getElementById("sound-graph");
    const { left, top, bottom } = graph.getBoundingClientRect();
    // 36 notes and 15 half-note volume levels, plus 23 px of effect row and lines (SoundGraphLayout).
    const noteHeight = Math.round((graph.height - 23) / 43.5);
    return { left, top, bottom, columnWidth: (graph.width - 1) / 32, noteHeight };
  });
}

export async function press(page, step, row) {
  const { left, top, columnWidth, noteHeight } = await graphMeasures(page);
  await page.mouse.move(left + (step + 0.5) * columnWidth, top + (row + 0.5) * noteHeight);
  await page.mouse.down();
}

export async function dragTo(page, step, row) {
  const { left, top, columnWidth, noteHeight } = await graphMeasures(page);
  await page.mouse.move(left + (step + 0.5) * columnWidth, top + (row + 0.5) * noteHeight);
}
