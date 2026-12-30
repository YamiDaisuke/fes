import { context, post } from "./audio.js";

const halfDuty = 2;

export function pulseRegisters(hz, volume, duty) {
  const registers = new Uint8Array(6);
  new DataView(registers.buffer).setUint32(0, Math.round(hz * 65536), true);
  registers[4] = volume;
  registers[5] = duty;
  return registers;
}

document.getElementById("play").addEventListener("click", () => post(pulseRegisters(440, 15, halfDuty)));
document.getElementById("stop").addEventListener("click", () => post(pulseRegisters(440, 0, halfDuty)));

const stateLine = document.getElementById("state");
setInterval(() => {
  const state = context?.state ?? "—";
  if (stateLine.textContent !== state) stateLine.textContent = state;
}, 500);

if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("sw.js").catch((error) => console.warn(`The sound check can't work offline: ${error}`));
}
