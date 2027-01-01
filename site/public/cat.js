// Runs the app's own cat (cat.wasm, see ../engine) and paints it on a canvas.

export const ACTS = ["boop", "bap", "chase", "wave", "investigate", "peek", "toes", "knead", "stretch", "scratch", "zoomies", "grabby",
  "hunt", "snatch", "wash", "peekaboo", "roar", "yawn", "sneeze", "poof", "tail", "chasetail", "tuck", "treat", "yarn", "laser", "gift", "steal"];
export const COATS = ["socks", "ginger", "peach", "tan", "lilac", "silver", "tuxedo", "snow", "siamese", "midnight", "marmalade", "calico", "tiger"];
export const PAWS = ["chubby", "jelly", "mochi", "fluffy"];
export const GIFTS = ["button", "feather", "leaf", "shell", "acorn", "bottleCap", "key", "mouse"];
export const COSTUMES = ["santa", "witch", "party"];
export const NAPS = ["roll", "loaf"];
export const EDGES = ["top", "bottom", "left", "right"];
export const HAPPENINGS = ["petted", "highFive", "noseBoop", "treat", "yarn", "gift", "theft", "rescue", "snatch", "tailPull"];

let engine;

/// Resolves once there is a cat.
export async function wake(url = new URL("cat.wasm", import.meta.url)) {
  if (engine) return engine;
  let memory;
  const view = () => new DataView(memory.buffer);
  const none = () => 0;
  // The little that Swift asks of an operating system.
  const wasi = new Proxy({
    random_get(at, length) { crypto.getRandomValues(new Uint8Array(memory.buffer, at, length)); return 0; },
    clock_time_get(_, __, at) { view().setBigUint64(at, BigInt(Math.round(performance.now() * 1e6)), true); return 0; },
    environ_sizes_get(a, b) { view().setUint32(a, 0, true); view().setUint32(b, 0, true); return 0; },
    fd_write(_, list, count, at) {
      let text = "", total = 0;
      for (let i = 0; i < count; i++) {
        const from = view().getUint32(list + i * 8, true), size = view().getUint32(list + i * 8 + 4, true);
        text += new TextDecoder().decode(new Uint8Array(memory.buffer, from, size));
        total += size;
      }
      console.warn(text.trim());
      view().setUint32(at, total, true);
      return 0;
    },
    fd_prestat_get: () => 8,
    proc_exit(code) { throw new Error(`the cat left (${code})`); },
  }, { get: (known, name) => known[name] ?? none });
  const imports = { wasi_snapshot_preview1: wasi };
  const response = fetch(url);
  const { instance } = await WebAssembly.instantiateStreaming(response, imports)
    .catch(async () => WebAssembly.instantiate(await (await fetch(url)).arrayBuffer(), imports));
  memory = instance.exports.memory;
  instance.exports._initialize?.();
  engine = { ...instance.exports, floats: count => new Float32Array(memory.buffer, instance.exports.floats(), count) };
  return engine;
}

// MARK: Painting

const scratch = typeof document === "undefined" ? null : document.createElement("canvas");
const inks = new Map();

function ink(r, g, b, a) {
  const key = (Math.round(r * 255) << 16 | Math.round(g * 255) << 8 | Math.round(b * 255)) * 256 + Math.round(a * 255);
  let css = inks.get(key);
  if (!css) inks.set(key, css = `rgba(${r * 255 | 0},${g * 255 | 0},${b * 255 | 0},${a})`);
  return css;
}

/// Paints what the engine last wrote. `context` is scaled so that a unit is a CSS pixel; `density` is by how much.
export function paint(context, count, density, scale = 1, shadow = 0.26) {
  const f = engine.floats(count);
  let i = 0;
  const box = [Infinity, Infinity, -Infinity, -Infinity];
  box.marks = [];
  let isGround = true;
  const trace = path => {
    path?.beginPath();
    for (let ops = f[i++]; ops > 0; ops--) {
      switch (f[i++]) {
        case 0: path?.moveTo(f[i], f[i + 1]); i += 2; break;
        case 1: path?.lineTo(f[i], f[i + 1]); i += 2; break;
        case 2: path?.quadraticCurveTo(f[i], f[i + 1], f[i + 2], f[i + 3]); i += 4; break;
        case 3: path?.bezierCurveTo(f[i], f[i + 1], f[i + 2], f[i + 3], f[i + 4], f[i + 5]); i += 6; break;
        default: path?.closePath();
      }
    }
  };
  // How much of the drawing can be seen, wherever the context has been moved to.
  const { a: zoom, e: dx, f: dy } = context.getTransform(), { width: wide, height: high } = context.canvas;
  const [west, north, east, south] = [-dx / zoom - 40, -dy / zoom - 40, (wide - dx) / zoom + 40, (high - dy) / zoom + 40];
  for (let drawings = f[i++]; drawings > 0; drawings--) {
    const lift = f[i++], opacity = f[i++], left = f[i++], top = f[i++], right = f[i++], bottom = f[i++];
    let shapes = f[i++];
    // Only what can be seen.
    const x0 = Math.max(Math.floor(left) - 2, Math.floor(west)), y0 = Math.max(Math.floor(top) - 2, Math.floor(north));
    const x1 = Math.min(Math.ceil(right) + 2, east), y1 = Math.min(Math.ceil(bottom) + 2, south);
    const width = Math.ceil((x1 - x0) * density), height = Math.ceil((y1 - y0) * density);
    const isSeen = width > 0 && height > 0;
    const isClipped = f[i] > 0;
    // Prints are under everything else. What lies flat on top of a cat is part of it.
    if (lift >= 0) isGround = false;
    if (isGround && shapes > 0) box.marks.push([(left + right) / 2, (top + bottom) / 2]);
    let pen;
    if (isSeen) {
      // Shapes that share a shadow, or fade, are put together on the side first.
      if (scratch.width < width) scratch.width = width;
      if (scratch.height < height) scratch.height = height;
      pen = scratch.getContext("2d");
      pen.setTransform(1, 0, 0, 1, 0, 0);
      pen.clearRect(0, 0, width + 1, height + 1);
      pen.setTransform(density, 0, 0, density, -x0 * density, -y0 * density);
      pen.lineJoin = "round";
      pen.save();
    }
    trace(pen);
    if (isClipped) pen?.clip();
    for (; shapes > 0; shapes--) {
      const color = ink(f[i++], f[i++], f[i++], f[i++]), line = f[i++], isBlunt = f[i++];
      const path = isSeen ? pen : null;
      trace(path);
      if (!path) continue;
      if (line > 0) {
        path.lineWidth = line;
        path.lineCap = isBlunt ? "butt" : "round";
        path.strokeStyle = color;
        path.stroke();
      } else {
        path.fillStyle = color;
        path.fill();
      }
    }
    if (!isSeen) continue;
    pen.restore();
    context.save();
    context.globalAlpha = opacity;
    if (lift >= 0 && shadow > 0) {
      // The higher the paw, the softer and further away its shadow.
      context.shadowColor = `rgba(20,10,40,${shadow})`;
      context.shadowOffsetY = (2 + 7 * lift) * scale * density;
      context.shadowBlur = (4 + 7 * lift) * scale * density * 2;
    }
    context.drawImage(scratch, 0, 0, width, height, x0, y0, width / density, height / density);
    context.restore();
    const room = lift >= 0 ? (4 + 7 * lift) * scale * 3 + 12 : 2;
    box[0] = Math.min(box[0], x0 - room); box[1] = Math.min(box[1], y0 - room);
    box[2] = Math.max(box[2], x1 + room); box[3] = Math.max(box[3], y1 + room);
  }
  return box;
}

const index = (list, name) => name == null ? -1 : list.indexOf(name);

/// A place for one cat to come out into.
export class Stage {
  constructor(seed = Math.floor(Math.random() * 2 ** 32)) {
    this.id = engine.stage_new(seed);
    this.flags = 0;
  }

  /// `notch` is `{ x, width, height }`, from the top.
  screen(width, height, notch) {
    [this.width, this.height] = [width, height];
    engine.stage_screen(this.id, width, height, notch?.x ?? 0, notch?.width ?? 0, notch?.height ?? 0);
  }

  look({ coat = "ginger", paw, costume, size = 1, temperament = 0, isCalm = false, spot = 0 }) {
    engine.stage_look(this.id, index(COATS, coat), index(PAWS, paw), index(COSTUMES, costume), size, temperament, isCalm ? 1 : 0, spot);
  }

  /// Leave out the act to let the cat choose.
  perform(act, x, y, { gift, hour = new Date().getHours() } = {}) {
    engine.stage_perform(this.id, act === "idle" ? -2 : index(ACTS, act), index(GIFTS, gift), x, y, hour);
  }

  performFrom(edge, originX, originY, act, x, y, gift) {
    engine.stage_perform_from(this.id, index(ACTS, act), index(GIFTS, gift), EDGES.indexOf(edge), originX, originY, x, y);
  }

  sequel(x, y) { engine.stage_sequel(this.id, x, y); }

  tick(dt, x, y, isPressed = false) {
    this.flags = engine.stage_tick(this.id, dt, x, y, isPressed ? 1 : 0);
    this.happenings = this.flags >> 8 ? HAPPENINGS.filter((_, i) => this.flags >> 8 & 1 << i) : [];
    return this.flags;
  }

  get isPlaying() { return (this.flags & 1) !== 0; }
  get isShowing() { return (this.flags & 2) !== 0; }
  get isPurring() { return (this.flags & 4) !== 0; }
  get hold() { return this.flags & 8 ? { x: engine.stage_hold_x(this.id), y: engine.stage_hold_y(this.id) } : null; }
  get ball() { return [engine.stage_ball_x(this.id), engine.stage_ball_y(this.id)]; }
  get returns() { return (this.flags & 16) !== 0; }

  poke(x, y) { engine.stage_poke(this.id, x, y); }
  release() { engine.stage_release(this.id); }
  catches(x, y) { return engine.stage_catches(this.id, x, y) !== 0; }
  clear() { engine.stage_clear(this.id); this.flags = 0; }

  /// Paw prints that are new in what `paint` returned. Hearts lie flat as well, but they don't stay where they are.
  landed({ marks }) {
    const { marks: last = new Set(), known = new Set() } = this, prints = marks.filter(mark => last.has(`${mark}`) && !known.has(`${mark}`));
    this.marks = new Set(marks.map(String));
    this.known = new Set([...known, ...prints.map(String)].filter(mark => this.marks.has(mark)));
    return prints;
  }

  /// Returns what it covered, and everything that lies flat.
  paint(context, density, shadow) {
    const top = engine.stage_top(this.id);
    context.save();
    if (top > 0) {
      context.beginPath();
      context.rect(0, top, this.width, this.height);
      context.clip();
    }
    const box = paint(context, engine.stage_draw(this.id), density, engine.stage_scale(this.id), shadow);
    context.restore();
    return box;
  }
}

/// A corner to sleep in, for one cat.
export class Nook {
  constructor() {
    this.id = engine.nook_new();
    this.flags = 0;
  }

  screen(width, height) { engine.nook_screen(this.id, width, height); }
  look({ coat = "ginger", paw, costume }) { engine.nook_look(this.id, index(COATS, coat), index(PAWS, paw), index(COSTUMES, costume)); }

  /// Leave out `nap` to let the cat choose. `isShort` if it knows the way, and `isCalm` if it is just there, asleep.
  lie({ nap, corner = "right", hasCushion = true, isShort = false, isCalm = false, scale = 0.62, seed = Math.floor(Math.random() * 2 ** 32) } = {}) {
    engine.nook_lie(this.id, index(NAPS, nap), corner === "left" ? 0 : 1, hasCushion ? 1 : 0, isShort ? 1 : 0, isCalm ? 1 : 0, scale, seed);
    this.flags = 1;
  }

  tick(dt, x, y) {
    this.flags = engine.nook_tick(this.id, dt, x, y);
    this.happenings = this.flags >> 8 ? HAPPENINGS.filter((_, i) => this.flags >> 8 & 1 << i) : [];
    return this.flags;
  }

  get isOccupied() { return (this.flags & 1) !== 0; }
  /// Next to nothing moves, so a few pictures a second will do.
  get isResting() { return (this.flags & 2) !== 0; }

  /// One click opens an eye. The second of two quick ones sends it away, and then this is `true`.
  poke(x, y) {
    const now = performance.now(), isSecond = now - (this.poked ?? -1e4) < 450;
    this.poked = now;
    if (isSecond) this.leave(true);
    else engine.nook_poke(this.id, x, y);
    return isSecond;
  }

  leave(isQuick = false) { engine.nook_leave(this.id, isQuick ? 1 : 0); }
  catches(x, y) { return this.isOccupied && engine.nook_catches(this.id, x, y) !== 0; }
  clear() { engine.nook_clear(this.id); this.flags = 0; }
  paint(context, density) { return paint(context, engine.nook_draw(this.id), density); }
}

// MARK: Pictures

/// The cat in the middle of something, `time` seconds after it started.
export function picture(context, density, { act = "peekaboo", gift, edge = "top", time = 2.6, look = [0, 120], seed = 4, coat = "ginger", paw = "chubby",
  costume, size = 1, x = 0, y = 0, shadow }) {
  const count = engine.still(index(ACTS, act), index(GIFTS, gift), EDGES.indexOf(edge), time, look[0], look[1], seed,
    index(COATS, coat), index(PAWS, paw), index(COSTUMES, costume), size, x, y);
  return count ? paint(context, count, density, size, shadow) : null;
}

export function pawPicture(context, density, { coat = "ginger", paw = "chubby", costume, at = [0, 100], wrist = 0, bow = 0, splay = 0.4, lift = 0.5, palmDown = false,
  edge = "top", size = 1, x = 0, y = 0, shadow }) {
  paint(context, engine.still_paw(index(COATS, coat), index(PAWS, paw), index(COSTUMES, costume), at[0], at[1], wrist, bow, splay, lift, palmDown ? 1 : 0,
    EDGES.indexOf(edge), size, x, y), density, size, shadow);
}

export function giftPicture(context, density, { gift, turn = 0, size = 1, x = 0, y = 0, shadow }) {
  paint(context, engine.still_gift(index(GIFTS, gift), turn, size, x, y), density, size, shadow);
}
