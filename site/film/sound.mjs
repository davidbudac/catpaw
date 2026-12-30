// The film's music and noises, made of sine waves and plucked strings.
// `node sound.mjs sounds.json out.wav`; render.mjs writes the first and wants the second.
import { readFileSync, writeFileSync } from "node:fs";

const { length, scenes, sounds } = JSON.parse(readFileSync(process.argv[2]));
const RATE = 44100, total = Math.ceil((length + 0.5) * RATE);
const dry = [new Float32Array(total), new Float32Array(total)], wet = new Float32Array(total);
let seed = 7;
const noise = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 31) - 1;

function add(at, seconds, volume, pan, room, wave) {
  const from = Math.round(at * RATE), count = Math.round(seconds * RATE), left = Math.cos((pan + 1) * Math.PI / 4), right = Math.sin((pan + 1) * Math.PI / 4);
  for (let i = 0; i < count && from + i < total; i++) {
    if (from + i < 0) continue;
    const v = wave(i / RATE, i) * volume * Math.min(1, (count - i) / 200);
    dry[0][from + i] += v * left; dry[1][from + i] += v * right; wet[from + i] += v * room;
  }
}

const note = name => { const [, letter, flat, octave] = /([A-G])(b?)(\d)/.exec(name); return 440 * 2 ** (({ C: -9, D: -7, E: -5, F: -4, G: -2, A: 0, B: 2 }[letter] - (flat ? 1 : 0)) / 12 + (+octave - 4)); };

function pluck(at, hz, volume, pan = 0, seconds = 1.1, dull = 0.5) {
  const size = Math.round(RATE / hz), string = Float32Array.from({ length: size }, noise);
  for (let pass = 0; pass < 2; pass++) for (let i = 1; i < size; i++) string[i] = (string[i] + string[i - 1]) / 2;
  let last = 0;
  add(at, seconds, volume * 1.7, pan, 0.35, (_, i) => { const v = string[i % size]; string[i % size] = (v * (1 - dull * 0.5) + last * dull * 0.5) * 0.9965; last = v; return v; });
}
const mallet = (at, hz, volume, pan = 0, seconds = 0.9) => add(at, seconds, volume, pan, 0.6, t =>
  Math.sin(2 * Math.PI * hz * t) * Math.exp(-t * 5.5) + 0.28 * Math.sin(2 * Math.PI * hz * 3.93 * t) * Math.exp(-t * 22) + 0.1 * Math.sin(2 * Math.PI * hz * 9.2 * t) * Math.exp(-t * 50));
const box = (at, hz, volume, pan = 0) => add(at, 2.2, volume, pan, 0.9, t => (Math.sin(2 * Math.PI * hz * t) + 0.35 * Math.sin(4 * Math.PI * hz * t) + 0.12 * Math.sin(2 * Math.PI * hz * 5.4 * t) * Math.exp(-t * 9)) * Math.exp(-t * 2.6));
const bass = (at, hz, volume) => add(at, 0.5, volume, 0, 0.1, t => (Math.sin(2 * Math.PI * hz * t) + 0.25 * Math.sin(4 * Math.PI * hz * t)) * Math.exp(-t * 6) * Math.min(1, t * 200));
function shaker(at, volume) { let low = 0; add(at, 0.07, volume, 0.35, 0.2, t => { const n = noise(); low += (n - low) * 0.5; return (n - low) * Math.exp(-t * 60) * Math.min(1, t * 400); }); }

// MARK: Music

const BEAT = 60 / 112, BAR = BEAT * 4, bed = scenes.find(scene => scene.id === "bed"), end = scenes.find(scene => scene.id === "end");
const CHORDS = [["F2", "A3", "C4", "F4"], ["E2", "G3", "C4", "E4"], ["D2", "A3", "D4", "F4"], ["Bb1", "Bb3", "D4", "F4"], ["F2", "A3", "C4", "F4"], ["A2", "A3", "C4", "E4"], ["Bb1", "Bb3", "D4", "F4"], ["C2", "G3", "C4", "E4"]];
const TUNE = ["A4 . C5 A4 . F5 . C5", "G4 . C5 G4 . E5 . .", "F4 . A4 F4 . D5 . C5", "D5 . Bb4 . F4 . . .", "A4 . C5 A4 . F5 . G5", "A5 . G5 . E5 . C5 .", "D5 . F5 D5 . C5 Bb4 .", "C5 . . E4 G4 C5 . ."].map(bar => bar.split(" "));
const swing = i => (Math.floor(i / 2) + (i % 2 ? 0.58 : 0)) * BEAT;

for (let bar = 0; bar * BAR < bed.from - 0.1; bar++) {
  const at = bar * BAR, chord = CHORDS[bar % 8], tune = TUNE[bar % 8], isIntro = bar < 2, isFull = bar >= 4;
  for (let i = 0; i < 8; i++) {
    const t = at + swing(i);
    if (t > bed.from - 0.15) break;
    // The strum: bass, chord, bass, chord.
    if (i % 4 === 0 && !isIntro) bass(t, note(chord[0]) * (i === 4 ? 1.498 : 1), 0.22);
    if (i % 4 === 2) chord.slice(1).forEach((name, n) => pluck(t + n * 0.012, note(name), 0.1, -0.35 + n * 0.12, 0.6));
    if (i % 2 === 1 && isFull) chord.slice(2).forEach((name, n) => pluck(t + n * 0.01, note(name), 0.045, -0.3, 0.3));
    if (isFull) shaker(t, i % 2 ? 0.05 : 0.08);
    if (tune[i] !== "." && !isIntro) mallet(t, note(tune[i]) * (Math.floor(bar / 8) % 2 ? 2 : 1), Math.floor(bar / 8) % 2 ? 0.1 : 0.15, 0.25);
    if (isIntro && i % 4 === 0) pluck(t, note(chord[1 + i / 4]), 0.13, -0.2, 0.9);
  }
}
// Bedtime: the same tune, slower, on a music box.
const SLOW = 0.4;
"A4 C5 F5 C5 G4 C5 E5 C5 F4 A4 D5 A4 D5 F4".split(" ").forEach((name, i) => box(bed.from + 0.3 + i * SLOW, note(name) * 2, 0.06, 0.2 - (i % 3) * 0.2));
["F2", "E2", "D2", "Bb1"].forEach((name, i) => bass(bed.from + 0.3 + i * 4 * SLOW, note(name) * 2, 0.09));
// And a bow.
[["F2", 0], ["C3", 1], ["F2", 2]].forEach(([name, i]) => bass(end.from + 0.35 + i * BEAT, note(name), 0.22));
"C5 F5 A5 C6 . A5 C6".split(" ").forEach((name, i) => name !== "." && mallet(end.from + 0.35 + i * BEAT / 2, note(name), 0.15, 0.2));
["F3", "A3", "C4", "F4", "A4", "C5", "F5"].forEach((name, i) => pluck(end.from + 0.35 + 4 * BEAT + i * 0.035, note(name), 0.13, -0.3 + i * 0.1, 2.6, 0.35));

// MARK: Noises

const glide = (at, a, b, seconds, volume, pan = 0) => { let phase = 0; add(at, seconds, volume, pan, 0.3, t => { phase += 2 * Math.PI * (a * (b / a) ** (t / seconds)) / RATE; return Math.sin(phase) * Math.sin(Math.PI * Math.min(t / seconds, 1)) ** 0.6; }); };
function whoosh(at, seconds, volume) { let low = 0, band = 0; add(at, seconds, volume, 0, 0.3, t => { const p = t / seconds, k = 0.04 + 0.22 * Math.sin(Math.PI * p); low += (noise() - low) * k; band += (low - band) * k * 0.4; return (low - band) * Math.sin(Math.PI * p) * 3; }); }
const NOISES = {
  pop: (at, n) => { glide(at, 260 + n * 30, 520 + n * 60, 0.07, 0.13, n % 6 / 3 - 0.8); mallet(at + 0.03, note(["F4", "G4", "A4", "C5", "D5", "F5", "G5", "A5", "C6", "D6", "F6", "A6"][n]), 0.07, n % 6 / 3 - 0.8, 0.5); },
  tap: at => { let phase = 0; add(at, 0.16, 0.5, 0, 0.35, t => { phase += 2 * Math.PI * (95 + 190 * Math.exp(-t * 55)) / RATE; return Math.sin(phase) * Math.exp(-t * 26); }); add(at, 0.02, 0.12, 0, 0.2, t => noise() * Math.exp(-t * 250)); },
  click: at => add(at, 0.03, 0.16, 0.1, 0.1, t => Math.sin(2 * Math.PI * 2300 * t) * Math.exp(-t * 220)),
  out: at => glide(at + 0.12, 330, 620, 0.12, 0.14),
  highFive: at => { NOISES.tap(at); add(at, 0.09, 0.3, 0, 0.6, t => noise() * Math.exp(-t * 70)); mallet(at + 0.02, note("C6"), 0.1); mallet(at + 0.09, note("F6"), 0.1); },
  snatch: at => { whoosh(at - 0.08, 0.3, 0.6); [6, 5, 3, 1].forEach((n, i) => pluck(at + i * 0.045, 220 * 1.122 ** n, 0.16, 0, 0.3)); },
  throw: at => { glide(at, 420, 900, 0.22, 0.09); whoosh(at, 0.35, 0.4); },
  treat: at => [0, 0.17, 0.33].forEach(d => { let low = 0; add(at + d, 0.08, 0.35, 0, 0.1, t => { low += (noise() - low) * 0.25; return low * Math.exp(-t * 38); }); }),
  gift: at => ["A5", "C6", "F6", "A6"].forEach((name, i) => box(at + i * 0.075, note(name), 0.09, 0.1)),
};
for (const { at, what, n } of sounds) NOISES[what]?.(at, n);

// A purr: one long rumble for every stretch of petting, in and out like breath.
const purring = sounds.filter(({ what }) => what === "purr").map(({ at }) => at);
for (let i = 0; i < purring.length;) {
  let last = i;
  while (last + 1 < purring.length && purring[last + 1] - purring[last] < 0.3) last++;
  const from = purring[i], seconds = purring[last] - from + 0.35;
  let low = 0, lower = 0;
  if (seconds > 0.5) add(from, seconds, 1.5, 0, 0.08, t => {
    low += (noise() - low) * 0.06; lower += (low - lower) * 0.06;
    const roll = Math.max(0, Math.sin(2 * Math.PI * 25 * t)) ** 2, breath = 0.65 + 0.35 * Math.sin(2 * Math.PI * 0.7 * t);
    return (lower * 3.2 * roll + 0.05 * Math.sin(2 * Math.PI * 50 * t) * roll) * breath * Math.min(1, t * 3, (seconds - t) * 3);
  });
  i = last + 1;
}

// MARK: The room it's in

for (const [side, delays] of [[0, [1557, 1617, 1491, 1422]], [1, [1580, 1640, 1514, 1445]]]) for (const delay of delays) {
  const line = new Float32Array(delay);
  let soft = 0;
  for (let i = 0; i < total; i++) { const v = line[i % delay]; soft += (v - soft) * 0.6; line[i % delay] = wet[i] + soft * 0.74; dry[side][i] += v * 0.09; }
}

let peak = 0;
for (const side of dry) for (const v of side) peak = Math.max(peak, Math.abs(v));
const gain = 1.25 / peak, data = Buffer.alloc(44 + total * 4);
data.write("RIFF", 0); data.writeUInt32LE(36 + total * 4, 4); data.write("WAVEfmt ", 8); data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(2, 22);
data.writeUInt32LE(RATE, 24); data.writeUInt32LE(RATE * 4, 28); data.writeUInt16LE(4, 32); data.writeUInt16LE(16, 34); data.write("data", 36); data.writeUInt32LE(total * 4, 40);
for (let i = 0; i < total; i++) for (const side of [0, 1]) {
  const fade = Math.min(1, (length - i / RATE) / 0.6);
  data.writeInt16LE(Math.round(Math.tanh(dry[side][i] * gain) * 0.94 * Math.max(fade, 0) * 32767), 44 + i * 4 + side * 2);
}
writeFileSync(process.argv[3], data);
console.log(`${length.toFixed(1)} s of sound, ${sounds.filter(({ what }) => what !== "purr").length} noises, peak ${peak.toFixed(2)}`);
