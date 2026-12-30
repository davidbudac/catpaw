// A minute with the cat. Every scene is a Mac with a hand that knows what it
// wants, and the app's own cat, which doesn't. `render.mjs` turns it into a video.
import { Stage, wake, picture, COATS } from "../public/cat.js";
import { wallpaper, menubar, appWindow, cursor, ripple } from "../public/desktop.js";

const NAME = new URLSearchParams(location.search).get("name") ?? "Tommi";
export const FPS = 60;
const W = 1280, H = 720, canvas = document.querySelector("canvas"), c = canvas.getContext("2d");
const BAR = 34, NOTCH = 210;
const ink = "#46294a", paper = "#fffaf0", ginger = "#ff994d";
const ease = p => p <= 0 ? 0 : p >= 1 ? 1 : p * p * (3 - 2 * p);
const spring = p => p <= 0 ? 0 : 1 - Math.exp(-7 * p) * Math.cos(9 * p);

/// From one place to the next, the way a hand moves a mouse. A `rub` is a hand on a cat.
const hand = stops => t => {
  let i = stops.findIndex(([time]) => time > t);
  if (i < 0) i = stops.length;
  const a = stops[Math.max(i - 1, 0)], b = stops[Math.min(i, stops.length - 1)];
  const p = b[0] > a[0] ? ease((t - a[0]) / (b[0] - a[0])) : 1, arc = Math.sin(p * Math.PI) * 0.06;
  const rub = (a[3] ?? 0) * Math.min(1, (t - a[0]) * 3);
  return [a[1] + (b[1] - a[1]) * p + arc * (b[2] - a[2]) + Math.sin(t * 1.7) * 1.2 + rub * Math.sin(t * 11), a[2] + (b[2] - a[2]) * p - arc * (b[1] - a[1]) + Math.cos(t * 1.3) * 1.2 + rub * 0.4 * Math.cos(t * 11)];
};

const mail = { title: "Inbox", kind: "mail", s: 17 }, sheet = { title: "Budget", kind: "sheet", s: 17 }, notes = { title: "Notes", kind: "notes", s: 17 };
const letter = (typed, s = 18) => ({ title: "New message", kind: "letter", s, typed });
const M = W / 2;

/// Cues are what the cat is asked to do, and when. Clicks are the hand's. The camera goes
/// from one `[time, zoom, x, y]` to the next.
const SCENES = [
  { id: "quiet", length: 5.8, theme: "morning", app: "Mail", clock: "8:57", coat: "ginger", paw: "chubby", seed: 5,
    says: [[0.5, 2.3, "This is your Mac"], [3.1, 5.6, "Something lives in it"]], camera: [[0, 1, M, 360], [1.7, 1.04, M, 330], [3, 2.1, M, 120], [5.8, 2.3, M, 120]],
    windows: t => [[90, 110, 540, 470, mail], [560, 190, 600, 430, letter(Math.min(0.2 + t * 0.12, 0.72))]],
    hand: hand([[0, 860, 560], [2.6, 850, 555], [3.8, 730, 250]]), cues: [[2.5, "toes"]] },
  { id: "meet", length: 5.9, card: true, seed: 4, size: 2.5, edge: "bottom", coat: "ginger", paw: "chubby",
    hand: hand([[0, 200, 200], [2, 260, 300], [4.2, 1050, 250], [7, 1000, 330]]), cues: [[0.25, "peekaboo"]] },
  { id: "boop", length: 4.7, theme: "morning", app: "Sheets", clock: "10:20", coat: "ginger", paw: "chubby", seed: 8,
    says: [[0.4, 4.5, "Double-click, and a paw comes to see"]], camera: [[0, 1.25, M, 220], [5.4, 1.5, M, 200]],
    windows: () => [[210, 100, 860, 345, sheet]], hand: hand([[0, 460, 400], [1, M + 60, 238], [5.6, M + 74, 232]]), clicks: [1.05, 1.22], cues: [[1.3, "bap"]] },
  { id: "pet", length: 7, theme: "noon", app: "Notes", clock: "11:42", coat: "ginger", paw: "chubby", seed: 4,
    says: [[1.7, 6.7, "Pet it. That helps with most things"]], camera: [[0, 1.35, M, 220], [1.2, 1.4, M, 220], [2.8, 2.05, M, 170], [6, 2.2, M, 170], [7, 2, M, 170]],
    windows: () => [[190, 130, 300, 300, notes]], hand: hand([[0, 900, 400], [1.7, 830, 330], [2.5, M + 8, 116, 0], [2.6, M + 8, 116, 27], [6.2, M + 8, 116, 27], [7, 820, 260]]), cues: [[0.2, "peekaboo"]] },
  { id: "five", length: 4.6, theme: "noon", app: "Mail", clock: "11:58", coat: "calico", paw: "jelly", seed: 21,
    says: [[0.5, 4.4, "High five"]], camera: [[0, 1.5, M, 220], [1.4, 1.6, M, 220], [4.6, 1.85, M, 200]],
    windows: () => [[120, 130, 420, 400, mail]], hand: hand([[0, 880, 360], [1.4, M + 12, 142], [4.2, M + 14, 140], [5, 800, 330]]), clicks: [1.8, 3], cues: [[0.15, "wave"]] },
  { id: "lunch", length: 4.6, theme: "noon", app: "Notes", clock: "13:05", coat: "tuxedo", paw: "mochi", seed: 3,
    says: [[0.5, 4.4, "Lunch is fish"]], camera: [[0, 1.4, M, 220], [4.6, 1.7, M, 190]],
    windows: () => [[740, 150, 330, 300, notes]], hand: hand([[0, M - 40, 210], [1.1, M - 40, 210], [2.4, 470, 330], [6, 480, 320]]), cues: [[0.4, "treat"]] },
  { id: "yarn", length: 7.5, theme: "tea", app: "Mail", clock: "14:30", coat: "lilac", paw: "fluffy", seed: 14,
    says: [[0.6, 7.2, "Then there’s yarn"]], camera: [[0, 1.3, M, 240], [2.6, 1.3, M, 240], [4, 1, M, 360], [7.5, 1, M, 360]],
    windows: () => [[100, 150, 380, 400, mail]], hand: hand([[0, 860, 380], [2, 800, 330], [7.5, 860, 400]]), cues: [[0.2, "yarn"]], throws: true },
  { id: "heist", length: 6, theme: "tea", app: "Mail", clock: "15:40", coat: "midnight", paw: "chubby", seed: 12,
    says: [[0.4, 2.7, "Mind your cursor"], [4, 5.8, "You get it back"]], camera: [[0, 1.4, M, 230], [1.6, 1.45, M, 230], [2.7, 1.9, M, 180], [6, 2, M, 180]],
    windows: () => [[270, 150, 330, 300, letter(0.72, 15)]], hand: hand([[0, 460, 380], [1.6, 760, 320], [2.7, M + 26, 178], [3.3, M + 22, 150], [5.4, 780, 260]]), cues: [[0.3, "snatch"]] },
  { id: "gift", length: 5.3, theme: "dusk", app: "Sheets", clock: "17:12", coat: "siamese", paw: "jelly", seed: 4,
    says: [[0.5, 2.9, "Every now and then, a present"], [3.5, 5.1, "It’s a button. Say thank you"]], camera: [[0, 1.4, M, 230], [2.2, 1.45, M, 230], [3.3, 2, M, 190], [6, 2.1, M, 190]],
    windows: () => [[760, 105, 360, 185, sheet]], hand: hand([[0, 420, 400], [2.2, 460, 360]]), finds: [2.3, 3.2], clicks: [3.5], cues: [[0.2, "gift", "button"]] },
  { id: "coats", length: 5, coats: true, seed: 1 },
  { id: "bed", length: 6.6, theme: "night", app: "Mail", clock: "23:08", coat: "ginger", paw: "chubby", seed: 6, hour: 23,
    says: [[0.6, 5.9, "After eleven, it’s bedtime"]], camera: [[0, 1.3, M, 240], [6.6, 2, M, 170]],
    windows: () => [[330, 385, 620, 340, letter(0.35)]], hand: hand([[0, 830, 480], [3, 800, 460], [6.6, 810, 470]]), cues: [[0.3, "yawn"]] },
  { id: "end", length: 7.4, end: true, seed: 21, size: 1.75, edge: "top", coat: "ginger", paw: "chubby",
    hand: hand([[0, 1100, 640], [2.4, 1060, 620], [3.2, M + 10, 392], [7.2, M + 10, 392]]), cues: [[0.35, "wave"], [3.1, "bap"]] },
];

let start = 0;
for (const scene of SCENES) { scene.from = start; start += scene.length; }
export const LENGTH = start;

// MARK: Playing

let playing, stage, clicks, now, loose, bops, sounds = [];

function begin(scene) {
  playing = scene;
  stage = new Stage(scene.seed);
  stage.screen(W, H, scene.theme ? { x: M - NOTCH / 2, width: NOTCH, height: BAR } : null);
  stage.look({ coat: scene.coat, paw: scene.paw, size: scene.size ?? 1.3 });
  [clicks, now, loose, bops] = [[], 0, null, []];
  scene.caught = scene.present = null;
}

const sound = (what, more) => sounds.push({ at: +(playing.from + now).toFixed(3), what, ...more });

/// Where on the screen there is something of the cat's.
function find() {
  let [x, y, n] = [0, 0, 0];
  for (let i = 200; i < W - 200; i += 6) for (let k = BAR + 4; k < H; k += 6) if (stage.catches(i, k)) { x += i; y += k; n++; }
  return n ? [x / n, y / n] : null;
}

/// Follows the ball, takes it, and throws it. Needs to see where it is.
function player(scene) {
  const rest = scene.hand(now);
  if (scene.finds && now > scene.finds[0]) {
    const [from, to] = scene.finds, spot = scene.present ??= find() ?? [M, 190], p = ease((now - from) / (to - from)), back = ease((now - to - 1.2) / 1);
    return [rest[0] + (spot[0] + 4 - rest[0]) * p + 90 * back, rest[1] + (spot[1] + 4 - rest[1]) * p + 70 * back];
  }
  if (!scene.throws || now < 2.3) return rest;
  const t = now - 2.3;
  if (t < 0.7) return [850 + (scene.ball?.[0] - 850 || 0) * ease(t / 0.7), 420 + (scene.ball?.[1] - 420 || 0) * ease(t / 0.7)];
  if (t < 1.35) { const p = (t - 0.7) / 0.65, [x, y] = scene.caught ??= [...(scene.ball ?? [850, 420])]; return [x + 170 * ease(p), y + 120 * ease(p)]; }
  if (t < 1.6) { const p = (t - 1.35) / 0.25, [x, y] = scene.caught; return [x + 170 - 430 * p, y + 120 - 60 * p]; }
  const [x, y] = scene.caught, p = ease((t - 1.6) / 1.4);
  return [x - 260 + (980 - x + 260) * p, y + 60 + (500 - y - 60) * p];
}

function step(dt) {
  const scene = playing, before = now;
  now += dt;
  if (scene.coats) {
    for (let i = 0; i < 12; i++) if (before <= arrival(i) && now > arrival(i)) sound("pop", { n: i });
    return;
  }
  const [x, y] = player(scene);
  for (const [time, act, gift] of scene.cues ?? []) if (before <= time && now > time) {
    if (scene.edge) stage.performFrom(scene.edge, M, scene.edge === "top" ? 0 : H, act, x, y, gift);
    // From behind the notch, where everybody is looking.
    else stage.perform(act, act === "bap" || act === "treat" ? x : M + 6, act === "bap" || act === "treat" ? y : 170, { gift, hour: scene.hour ?? 12 });
    sound("out", { act });
  }
  const press = time => { stage.poke(x, y); clicks.push([x, y, time]); sound("click"); };
  for (const time of scene.clicks ?? []) {
    if (before <= time && now > time) press(time);
    if (before <= time + 0.12 && now > time + 0.12) stage.release();
  }
  if (scene.throws) {
    if (before <= 3.05 && now > 3.05) press(3.05);
    if (before <= 3.86 && now > 3.86) { stage.release(); sound("throw"); }
  }
  const held = stage.hold;
  stage.tick(dt, held?.x ?? x, held?.y ?? y);
  if (stage.hold) loose = stage.hold;
  else if (loose) {
    const part = Math.min(dt * 9, 1);
    loose = Math.hypot(x - loose.x, y - loose.y) < 3 ? null : { x: loose.x + (x - loose.x) * part, y: loose.y + (y - loose.y) * part };
  }
  for (const what of stage.happenings) sound(what);
  if (stage.isPurring) sound("purr");
}

// MARK: Drawing

function caption(string, from, to) {
  const p = spring((now - from) / 0.7), out = ease((now - to + 0.2) / 0.2);
  if (now < from || now > to) return;
  c.save();
  c.globalAlpha = Math.min((now - from) / 0.08, 1) * (1 - out);
  c.translate(M, 634 + (1 - p) * 46);
  c.rotate((1 - p) * -0.05);
  let size = 62;
  c.font = `${size}px "Bagel Fat One"`;
  const most = 1120, wide = c.measureText(string).width;
  if (wide > most) c.font = `${size *= most / wide}px "Bagel Fat One"`;
  c.textAlign = "center";
  c.textBaseline = "middle";
  c.lineJoin = "round";
  c.strokeStyle = "rgba(60,25,65,.22)"; c.lineWidth = 21; c.strokeText(string, 2, 6);
  c.strokeStyle = paper; c.lineWidth = 19; c.strokeText(string, 0, 0);
  c.fillStyle = ink; c.fillText(string, 0, 0);
  c.restore();
}

function big(string, x, y, size, color = ink) {
  c.font = `${size}px "Bagel Fat One"`;
  c.textAlign = "center";
  c.textBaseline = "middle";
  c.fillStyle = color;
  c.fillText(string, x, y);
}

const LOOSE = 0.03;

/// Letters that land one after the other, and hop when somebody hits them.
function landing(string, x, y, size, from, color = ink) {
  c.font = `${size}px "Bagel Fat One"`;
  // Every letter by its own width. The font pulls some pairs together, and big ones touch.
  c.fontKerning = "none";
  const gap = size * LOOSE;
  let left = x - (c.measureText(string).width + gap * (string.length - 1)) / 2;
  [...string].forEach((letter, i) => {
    const p = spring((now - from - i * 0.045) / 0.8), wide = c.measureText(letter).width;
    if (now > from + i * 0.045) {
      c.save();
      c.translate(left + wide / 2, y + (1 - p) * -70);
      c.rotate((1 - p) * 0.25 * (i % 2 ? 1 : -1));
      for (const [at, time] of bops) {
        const near = Math.max(0, 1 - Math.abs(left + wide / 2 - at) / 230), swing = Math.exp(-5 * (now - time)) * Math.sin(15 * (now - time)) * near;
        c.translate(0, swing * 16 + size * 0.36 * swing * 0.3);
        c.rotate(swing * 0.22 * Math.sign(left + wide / 2 - at || 1));
        c.scale(1 + swing * 0.16, 1 - swing * 0.3);
      }
      big(letter, 0, 0, size, color);
      c.restore();
    }
    left += wide + gap;
  });
  c.fontKerning = "auto";
}

function plain(top, bottom) {
  const sky = c.createLinearGradient(0, 0, 0, H);
  sky.addColorStop(0, top); sky.addColorStop(1, bottom);
  c.fillStyle = sky;
  c.fillRect(0, 0, W, H);
}

/// Where the camera is: `[zoom, x, y]`, never past the edge of the screen.
function lens(stops) {
  let i = stops.findIndex(([time]) => time > now);
  if (i < 0) i = stops.length;
  const a = stops[Math.max(i - 1, 0)], b = stops[Math.min(i, stops.length - 1)], p = b[0] > a[0] ? ease((now - a[0]) / (b[0] - a[0])) : 1;
  const [zoom, x, y] = [1, 2, 3].map(k => a[k] + (b[k] - a[k]) * p), keep = (v, size) => Math.min(0, Math.max(size - size * zoom, size / 2 - v * zoom));
  return [zoom, keep(x, W), keep(y, H)];
}

const arrival = i => 0.1 + i * 0.13;
const SWATCHES = ["#a9d6f5", "#cfe8d2", "#ffe3a6", "#ffd0b5", "#f6c1cf", "#d9cdf2"];

function draw(scale) {
  const scene = playing;
  const [zoom, dx, dy] = scene.camera ? lens(scene.camera) : [1, 0, 0];
  c.setTransform(scale * zoom, 0, 0, scale * zoom, dx * scale, dy * scale);
  if (scene.theme) {
    wallpaper(c, W, H, scene.theme);
    const windows = scene.windows(now);
    windows.forEach((window, i) => appWindow(c, ...window.slice(0, 4), { ...window[4], isFront: i === windows.length - 1 }));
    menubar(c, W, { height: BAR, notch: NOTCH, title: scene.app, clock: scene.clock, isDark: scene.theme === "night" });
  } else if (scene.card) {
    plain("#a9d6f5", "#e3f3fb");
    landing("Meet", M, 128, 88, 0.55);
    landing(NAME, M, 256, 176, 0.85);
  } else if (scene.end) {
    plain("#ffc98f", "#ffe9c7");
    landing(NAME, M, 420, 170, 0.5);
    const p = ease((now - 1.3) / 0.5);
    c.globalAlpha = p;
    c.font = '700 40px "Zen Maru Gothic"';
    c.textAlign = "center";
    c.fillStyle = ink;
    c.fillText("A cat for your Mac", M, 556 + (1 - p) * 16);
    c.globalAlpha = 1;
  } else if (scene.coats) {
    const cats = COATS.filter(coat => coat !== "tiger"), wide = W / 6, high = H / 2;
    cats.forEach((coat, i) => {
      const x = i % 6 * wide, y = Math.floor(i / 6) * high, from = arrival(i), p = spring((now - from) / 0.75);
      c.fillStyle = SWATCHES[(i + Math.floor(i / 6) * 3) % 6];
      c.fillRect(x, y, wide + 1, high + 1);
      if (now < from) return;
      c.save();
      c.beginPath(); c.rect(x, y, wide, high); c.clip();
      const blink = now > 3.2 + i * 0.04 && now < 3.42 + i * 0.04;
      picture(c, scale, { act: "peekaboo", edge: "bottom", time: blink ? 4.35 : 2.6 + Math.min(now, 1) * 0.1, look: [(M - x) * 0.5, 200], coat, size: 1.16, x: x + wide / 2, y: y + high + (1 - p) * 170 });
      c.restore();
    });
    if (now > 1.9) {
      const p = spring((now - 1.9) / 0.8);
      c.save();
      c.translate(M, 96 - (1 - p) * 60);
      c.font = '84px "Bagel Fat One"';
      c.textAlign = "center"; c.textBaseline = "middle"; c.lineJoin = "round";
      c.strokeStyle = "rgba(60,25,65,.25)"; c.lineWidth = 27; c.strokeText("Twelve coats. One is yours", 2, 7);
      c.strokeStyle = paper; c.lineWidth = 25; c.strokeText("Twelve coats. One is yours", 0, 0);
      c.fillStyle = ink; c.fillText("Twelve coats. One is yours", 0, 0);
      c.restore();
    }
    return;
  }
  const box = stage.paint(c, scale * zoom);
  if (scene.throws && stage.ball[0] >= 0) scene.ball = stage.ball;
  for (const [x] of stage.landed(box)) { sound("tap"); bops.push([x, now]); }
  for (const [x, y, time] of clicks) ripple(c, x, y, now - time);
  if (scene.theme) {
    const [x, y] = loose ? [loose.x, loose.y] : player(scene);
    const press = clicks.some(([, , time]) => now - time < 0.1) ? 1 : 0;
    cursor(c, x, y, 1.75, press);
  }
  c.setTransform(scale, 0, 0, scale, 0, 0);
  for (const [from, to, string] of scene.says ?? []) caption(string, from, to);
  iris();
}

/// Opens on the first scene, and closes on the last.
function iris() {
  const isFirst = playing === SCENES[0], isLast = playing === SCENES.at(-1), isBed = playing.id === "bed";
  const open = isFirst ? ease(now / 0.6) : isBed ? 1 - ease((now - playing.length + 0.55) / 0.5) : isLast ? 1 : 1;
  if (open >= 1) return;
  const [x, y] = isBed ? [M, 130] : [M, H / 2];
  c.beginPath();
  c.rect(0, 0, W, H);
  c.arc(x, y, Math.max(open * 1000, 0.01), 0, Math.PI * 2, true);
  c.fillStyle = "#2a1c33";
  c.fill();
}

// MARK: For render.mjs

window.film = {
  FPS, LENGTH, scenes: SCENES.map(({ id, from, length }) => ({ id, from, length })),
  async ready() { await wake(new URL("../public/cat.wasm", import.meta.url)); await Promise.all(['60px "Bagel Fat One"', '500 20px "Zen Maru Gothic"', '700 20px "Zen Maru Gothic"'].map(font => document.fonts.load(font))); },
  begin(i) { begin(SCENES[i]); sounds = []; },
  /// One more frame of this scene.
  next(isDrawn = true, scale = canvas.width / W) { for (let i = 0; i < 4; i++) step(1 / FPS / 4); draw(scale); if (!isDrawn) return null; return canvas.toDataURL("image/jpeg", 0.95); },
  sounds: () => sounds,
};
if (!new URLSearchParams(location.search).has("still")) {
  await window.film.ready();
  let i = 0;
  begin(SCENES[0]);
  const frame = () => { window.film.next(false); if (now >= playing.length) begin(SCENES[i = (i + 1) % SCENES.length]); requestAnimationFrame(frame); };
  requestAnimationFrame(frame);
}
