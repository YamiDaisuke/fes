import { setSoundOn } from "./audio.js";
import { readPreference, writePreference } from "./preferences.js";

const soundPreferenceKey = "fes-sound";

export function startSoundKey() {
  const soundKey = document.getElementById("sound-toggle");
  const applySound = (on) => {
    soundKey.setAttribute("aria-pressed", String(on));
    setSoundOn(on);
  };
  applySound(readPreference(soundPreferenceKey) !== "off");
  soundKey.addEventListener("click", () => {
    const on = soundKey.getAttribute("aria-pressed") !== "true";
    applySound(on);
    writePreference(soundPreferenceKey, on ? "on" : "off");
  });
}
