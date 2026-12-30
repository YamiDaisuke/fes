import { context, synthNode, post } from "./audio.js";

const consoleFrameRate = 60;
const framePeriod = 1000 / consoleFrameRate;
const mostFramesPerCallback = 4;
const tickCheckMs = 10_000;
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

// Answers come back in write order, and unlock() replays just the last write made before the node existed (decision 071).
const answerWaiters = [];
let wroteBeforeNodeExisted = false;
let listening = false;

function send(registers, onAnswer = null) {
  if (!synthNode) {
    wroteBeforeNodeExisted = true;
  } else {
    if (!listening) {
      listening = true;
      synthNode.port.onmessage = (event) => answerWaiters.shift()?.(event.data);
      if (wroteBeforeNodeExisted) answerWaiters.push(null);
    }
    answerWaiters.push(onAnswer);
  }
  post(registers);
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
let tickCheckRunning = false;

function currentRegisters() {
  const [pulse1Volume, pulse2Volume, waveVolume, noiseVolume] = Array.from(channelKeys, (key) => (isPressed(key) ? tone.volume : 0));
  const channels = [
    { hz: tone.hz, volume: pulse1Volume, tone: tone.duty },
    { hz: tone.hz * 1.5, volume: pulse2Volume, tone: tone.duty },
    { hz: tone.hz / 2, volume: waveVolume, tone: 0 },
    { hz: tone.hz * 16, volume: noiseVolume, tone: isPressed(shortNoiseKey) ? 1 : 0 },
  ];
  return apuRegisters(channels, triangleWave);
}

function playTone(onAnswer) {
  send(currentRegisters(), onAnswer);
}

for (const key of document.querySelectorAll("[data-hz]")) {
  key.addEventListener("click", () => {
    tone.hz = Number(key.dataset.hz);
    tone.volume = 15;
    playTone();
  });
}
document.getElementById("stop").addEventListener("click", () => {
  tone.volume = 0;
  playTone();
});
const dutyKeys = document.querySelectorAll("[data-duty]");
for (const key of dutyKeys) {
  key.addEventListener("click", () => {
    tone.duty = Number(key.dataset.duty);
    for (const dutyKey of dutyKeys) dutyKey.setAttribute("aria-pressed", String(dutyKey === key));
    playTone();
  });
}
for (const key of [...channelKeys, shortNoiseKey]) {
  key.addEventListener("click", () => {
    togglePressed(key);
    playTone();
  });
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

async function synthReady() {
  while (!synthNode) await new Promise(requestAnimationFrame);
}

const busyFramesKey = document.getElementById("busy-frames");
busyFramesKey.addEventListener("click", () => togglePressed(busyFramesKey));

const tickResult = document.getElementById("tick-result");
document.getElementById("tick-start").addEventListener("click", async () => {
  if (tickCheckRunning) return;
  tickCheckRunning = true;
  tickResult.textContent = "Running…";
  await synthReady();
  runTickCheck();
});

function runTickCheck() {
  const busyFrames = isPressed(busyFramesKey);
  const arrivals = [];
  let posts = 0;
  let finished = false;
  function recordArrival(frame) {
    arrivals.push(frame);
    if (finished) showTickResult(posts, arrivals);
  }

  let endTime;
  let lastTime;
  let owedMs = framePeriod;
  function runFrames(now) {
    endTime ??= now + tickCheckMs;
    owedMs += now - (lastTime ?? now);
    lastTime = now;
    // The 1 ms slack keeps a 60 Hz display's timer jitter from alternating 0 and 2 frames.
    const framesDue = Math.floor((owedMs + 1) / framePeriod);
    const framesToRun = Math.min(framesDue, mostFramesPerCallback);
    for (let i = 0; i < framesToRun; i++) {
      if (busyFrames) {
        const busyUntil = performance.now() + busyFrameMs;
        while (performance.now() < busyUntil) {}
      }
      send(currentRegisters(), recordArrival);
      posts += 1;
    }
    owedMs = framesDue > mostFramesPerCallback ? 0 : owedMs - framesDue * framePeriod;
    if (now < endTime) {
      requestAnimationFrame(runFrames);
    } else {
      tickCheckRunning = false;
      finished = true;
      showTickResult(posts, arrivals);
    }
  }
  requestAnimationFrame(runFrames);
}

function showTickResult(posts, arrivals) {
  const counts = `Posts ${posts}, answers ${arrivals.length}.`;
  if (arrivals.length < 2) {
    tickResult.textContent = `${counts} Too few answers to time.`;
    return;
  }
  const { median, p95, worst, delayNeeded } = tickStatistics(arrivals, context.sampleRate);
  tickResult.textContent = `${counts} Gaps: median ${formatMs(median)}, 95th percentile ${formatMs(p95)}, worst ${formatMs(worst)}. Delay needed ${formatMs(delayNeeded)}. Times are in steps of 128 samples.`;
}

const tapResult = document.getElementById("tap-result");
const tapPad = document.getElementById("tap-pad");
const recentTapMs = [];

tapPad.addEventListener("pointerdown", (event) => {
  tapPad.setPointerCapture(event.pointerId);
  tone.volume = 15;
  playTone(() => showTap(performance.now() - event.timeStamp));
});
for (const type of ["pointerup", "pointercancel"]) {
  tapPad.addEventListener(type, () => {
    tone.volume = 0;
    playTone();
  });
}

function showTap(ms) {
  recentTapMs.push(ms);
  if (recentTapMs.length > tapsShown) recentTapMs.shift();
  const median = percentile(recentTapMs.toSorted((a, b) => a - b), 0.5);
  const toSpeaker = median + (context.baseLatency + context.outputLatency) * 1000;
  tapResult.textContent = `Last taps: ${recentTapMs.map(formatMs).join(", ")}. Median ${formatMs(median)}. To the speaker ≈ ${formatMs(toSpeaker)}.`;
}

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
