import { context, synthNode, post } from "./audio.js";

const consoleFrameRate = 60;
const framePeriod = 1000 / consoleFrameRate;
const mostFramesPerCallback = 4;
const tickCheckFrames = 10 * consoleFrameRate;
const busyFrameMs = 8;
const tapsShown = 10;
const triangleWave = Array.from({ length: 32 }, (_, i) => Math.min(i, 31 - i));

export function apuRegisters(channels, waveTable = []) {
  const registers = new Uint8Array(56);
  const view = new DataView(registers.buffer);
  channels.forEach(({ hz, volume, tone }, channel) => {
    view.setUint32(channel * 6, Math.round(hz * 65536), true);
    registers[channel * 6 + 4] = volume;
    registers[channel * 6 + 5] = tone;
  });
  registers.set(waveTable, 24);
  return registers;
}

function percentile(sortedValues, fraction) {
  return sortedValues[Math.ceil(fraction * sortedValues.length) - 1];
}

export function tickStatistics(arrivalFrames, sampleRate) {
  const msPerSample = 1000 / sampleRate;
  const gaps = arrivalFrames.slice(1).map((arrival, i) => (arrival - arrivalFrames[i]) * msPerSample);
  gaps.sort((a, b) => a - b);
  const lateness = arrivalFrames.map((arrival, frame) => arrival - (frame * sampleRate) / consoleFrameRate);
  return {
    median: percentile(gaps, 0.5),
    p95: percentile(gaps, 0.95),
    worst: gaps.at(-1),
    delayNeeded: (Math.max(...lateness) - Math.min(...lateness)) * msPerSample,
  };
}

function formatMs(ms) {
  return `${ms.toFixed(1)} ms`;
}

function isPressed(key) {
  return key.getAttribute("aria-pressed") === "true";
}

function togglePressed(key) {
  key.setAttribute("aria-pressed", String(!isPressed(key)));
}

const tone = { hz: 440, volume: 0, duty: 2 };
const channelKeys = document.querySelectorAll("[data-channel]");
const shortNoiseKey = document.getElementById("short-noise");
const busyFramesKey = document.getElementById("busy-frames");
const arpeggioKey = document.getElementById("arpeggio");
const arpeggioRatios = [1, 5 / 4, 3 / 2];

function registersOf(frame) {
  const hz = tone.hz * (isPressed(arpeggioKey) ? arpeggioRatios[frame % arpeggioRatios.length] : 1);
  const [pulse1Volume, pulse2Volume, waveVolume, noiseVolume] = Array.from(channelKeys, (key) => (isPressed(key) ? tone.volume : 0));
  const channels = [
    { hz, volume: pulse1Volume, tone: tone.duty },
    { hz: hz * 1.5, volume: pulse2Volume, tone: tone.duty },
    { hz: hz / 2, volume: waveVolume, tone: 0 },
    { hz: hz * 16, volume: noiseVolume, tone: isPressed(shortNoiseKey) ? 1 : 0 },
  ];
  return apuRegisters(channels, triangleWave);
}

for (const key of document.querySelectorAll("[data-hz]")) {
  key.addEventListener("click", () => {
    tone.hz = Number(key.dataset.hz);
    tone.volume = 15;
  });
}
document.getElementById("stop").addEventListener("click", () => {
  tone.volume = 0;
});
const dutyKeys = document.querySelectorAll("[data-duty]");
for (const key of dutyKeys) {
  key.addEventListener("click", () => {
    tone.duty = Number(key.dataset.duty);
    for (const dutyKey of dutyKeys) dutyKey.setAttribute("aria-pressed", String(dutyKey === key));
  });
}
for (const key of [...channelKeys, shortNoiseKey, arpeggioKey, busyFramesKey]) {
  key.addEventListener("click", () => togglePressed(key));
}

function showReadouts() {
  if (!context) return;
  context.onstatechange = showReadouts;
  document.getElementById("state").textContent = context.state;
  document.getElementById("sample-rate").textContent = `${context.sampleRate} Hz`;
  document.getElementById("base-latency").textContent = formatMs(context.baseLatency * 1000);
  document.getElementById("output-latency").textContent = formatMs(context.outputLatency * 1000);
}
setInterval(showReadouts, 500);

let nextFrame = 0;
let lastTime;
let owedMs = framePeriod;

// Copies the pacing of drawFrame in boot.js, so the numbers here hold for the app.
function runFrames(now) {
  owedMs += now - (lastTime ?? now);
  lastTime = now;
  // The 1 ms slack keeps a 60 Hz display's timer jitter from alternating 0 and 2 frames.
  const framesDue = Math.floor((owedMs + 1) / framePeriod);
  const framesToRun = Math.min(framesDue, mostFramesPerCallback);
  for (let i = 0; i < framesToRun; i++) {
    if (isPressed(busyFramesKey)) {
      const busyUntil = performance.now() + busyFrameMs;
      while (performance.now() < busyUntil) {}
    }
    post(nextFrame, registersOf(nextFrame), true);
    nextFrame += 1;
  }
  owedMs = framesDue > mostFramesPerCallback ? 0 : owedMs - framesDue * framePeriod;
  requestAnimationFrame(runFrames);
}
requestAnimationFrame(runFrames);

const tickResult = document.getElementById("tick-result");
let tickCheck = null;

document.getElementById("tick-start").addEventListener("click", () => {
  if (tickCheck) return;
  tickCheck = { arrivals: [], lateFrames: 0 };
  tickResult.textContent = "Running…";
});

function recordTick({ arrival, samplesEarly }) {
  tickCheck.arrivals.push(arrival);
  if (samplesEarly < 0) tickCheck.lateFrames += 1;
  if (tickCheck.arrivals.length === tickCheckFrames) {
    showTickResult(tickCheck);
    tickCheck = null;
  }
}

function showTickResult({ arrivals, lateFrames }) {
  const { median, p95, worst, delayNeeded } = tickStatistics(arrivals, context.sampleRate);
  tickResult.textContent = `Late frames ${lateFrames} of ${arrivals.length}. Gaps: median ${formatMs(median)}, 95th percentile ${formatMs(p95)}, worst ${formatMs(worst)}. Delay needed ${formatMs(delayNeeded)}. Times are in steps of 128 samples.`;
}

const tapResult = document.getElementById("tap-result");
const tapPad = document.getElementById("tap-pad");
const recentTapMs = [];
let tap = null;

tapPad.addEventListener("pointerdown", (event) => {
  tapPad.setPointerCapture(event.pointerId);
  tone.volume = 15;
  tap = { frame: nextFrame, time: event.timeStamp };
});
for (const type of ["pointerup", "pointercancel"]) {
  tapPad.addEventListener(type, () => {
    tone.volume = 0;
  });
}

function showTap({ samplesEarly }) {
  const queuedMs = (Math.max(0, samplesEarly) / context.sampleRate) * 1000;
  recentTapMs.push(performance.now() - tap.time + queuedMs);
  if (recentTapMs.length > tapsShown) recentTapMs.shift();
  const median = percentile(recentTapMs.toSorted((a, b) => a - b), 0.5);
  const toSpeaker = median + (context.baseLatency + context.outputLatency) * 1000;
  tapResult.textContent = `Last taps: ${recentTapMs.map(formatMs).join(", ")}. Median ${formatMs(median)}. To the speaker ≈ ${formatMs(toSpeaker)}.`;
}

async function listenForAnswers() {
  while (!synthNode) await new Promise(requestAnimationFrame);
  synthNode.port.onmessage = ({ data: answer }) => {
    if (answer.frame === tap?.frame) showTap(answer);
    if (tickCheck) recordTick(answer);
  };
}
listenForAnswers();

const playbackKey = document.getElementById("playback-session");
if ("audioSession" in navigator) {
  playbackKey.addEventListener("click", () => {
    const playback = navigator.audioSession.type !== "playback";
    navigator.audioSession.type = playback ? "playback" : "auto";
    playbackKey.setAttribute("aria-pressed", String(playback));
  });
} else {
  playbackKey.hidden = true;
  document.getElementById("playback-session-missing").hidden = false;
}

if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("sw.js").catch((error) => console.warn(`The sound check can't work offline: ${error}`));
}
