import { Stage, Nook, wake, picture, pawPicture, giftPicture, COATS, PAWS, GIFTS } from "./cat.js?5";
import { wallpaper, menubar, appWindow, cursor as arrow, ripple } from "./desktop.js";

/// What the shop needs. Without a `url` the button only stamps the certificate.
const SHOP = { price: "Not for sale yet", url: "" };
/// Change it in index.html, and here.
const NAME = "Tommi";

const COAT_NAMES = { socks: "Charcoal", ginger: "Ginger", peach: "Peach", tan: "Tan", lilac: "Lilac", silver: "Silver", tuxedo: "Tuxedo", snow: "Snow",
  siamese: "Siamese", midnight: "Midnight", marmalade: "Marmalade", calico: "Calico" };
const PAW_NAMES = { chubby: "Chubby", jelly: "Jelly beans", mochi: "Mochi", fluffy: "Fluffy" };
const GIFT_NAMES = { button: "Button", feather: "Feather", leaf: "Leaf", shell: "Seashell", acorn: "Acorn", bottleCap: "Bottle cap", key: "Somebody’s key", mouse: "Mouse (toy)" };
const TRICKS = { bap: "Bap bap bap", peekaboo: "Peekaboo", hunt: "Sneak attack", knead: "Make biscuits", chasetail: "Chase its tail", wash: "Wash up",
  zoomies: "Zoomies", tuck: "Hide the mouse", sneeze: "Sneeze", poof: "Poofy sneeze", snatch: "Steal the cursor", tail: "Swish tail", yawn: "Big yawn" };

const $ = (query, within = document) => within.querySelector(query);
const $$ = (query, within = document) => [...within.querySelectorAll(query)];
const calm = matchMedia("(prefers-reduced-motion: reduce)");
const density = () => Math.min(devicePixelRatio || 1, 2.5);
const wait = seconds => new Promise(done => setTimeout(done, seconds * 1000));

// MARK: What the page remembers

const me = { name: "", coat: "ginger", paw: "chubby", counts: {}, gifts: [], since: Date.now() };
try { Object.assign(me, JSON.parse(localStorage.getItem("cat") ?? "{}")); } catch { /* then it forgets */ }
if (!COAT_NAMES[me.coat]) me.coat = "ginger";
if (!PAW_NAMES[me.paw]) me.paw = "chubby";
const save = () => { try { localStorage.setItem("cat", JSON.stringify(me)); } catch { /* fine */ } };
const name = () => me.name.trim() || NAME;

/// What the app would have it wear today.
const costume = (() => {
  const now = new Date(), month = now.getMonth() + 1, day = now.getDate();
  if ((month === 12 && day === 31) || (month === 1 && day === 1)) return "party";
  return month === 12 ? "santa" : month === 10 && day >= 24 ? "witch" : undefined;
})();

// MARK: Words

function rename() {
  for (const place of $$("[data-name]")) place.textContent = name();
  const coat = COAT_NAMES[me.coat].toLowerCase();
  for (const place of $$("[data-coat]")) place.textContent = `${/^[aeiou]/.test(coat) ? "An" : "A"} ${coat} cat`;
  for (const place of $$("[data-paw]")) place.textContent = me.paw === "jelly" ? "jelly bean" : PAW_NAMES[me.paw].toLowerCase();
  $("#coat-name").textContent = COAT_NAMES[me.coat];
  $("#paw-name").textContent = PAW_NAMES[me.paw];
}

function readDiary() {
  const lines = { petted: n => n === 1 ? "Was petted once" : `Was petted ${n} times`, highFive: n => n === 1 ? "Gave a high five" : `${n} high fives`,
    noseBoop: n => n === 1 ? "Had my nose booped" : `${n} nose boops`, treat: n => n === 1 ? "Ate a fish" : `${n} fish eaten`,
    yarn: n => n === 1 ? "Played with a ball of yarn" : `${n} balls of yarn played with`, gift: n => n === 1 ? "Brought you a present" : `Brought you ${n} presents`,
    snatch: n => n === 1 ? "Caught the cursor" : `Caught the cursor ${n} times`, tailPull: n => n === 1 ? "Had my tail pulled. Rude." : `${n} tail pulls. Rude.` };
  const written = Object.entries(lines).filter(([what]) => me.counts[what]).map(([what, line]) => line(me.counts[what]));
  $(".date").textContent = new Date(me.since).toLocaleDateString("en", { weekday: "long", day: "numeric", month: "long" });
  $(".lines").replaceChildren(...["Met somebody new", ...written].map(text => Object.assign(document.createElement("li"), { textContent: text })));
  for (const slot of $$(".shelf li")) {
    const isFound = me.gifts.includes(slot.dataset.gift);
    slot.classList.toggle("is-found", isFound);
    slot.lastElementChild.textContent = isFound ? GIFT_NAMES[slot.dataset.gift] : "?";
  }
  const left = GIFTS.length - me.gifts.length;
  $(".shelf-note").textContent = left === GIFTS.length ? "Nothing yet. Stay a little." : left ? `${left} more to find. They come sooner if you pet the cat.` : "All eight. That’s how you know it’s love.";
}

function remember(what) {
  me.counts[what] = (me.counts[what] ?? 0) + 1;
  save();
  readDiary();
}

function keep(gift) {
  if (!me.gifts.includes(gift)) me.gifts.push(gift);
  save();
  readDiary();
  const slot = $(`.shelf [data-gift="${gift}"]`);
  slot.classList.add("is-new");
  setTimeout(() => slot.classList.remove("is-new"), 700);
  $("#news").textContent = `${name()} gave you something: ${GIFT_NAMES[gift]}. It’s in the diary.`;
}

const nextGift = () => {
  const fresh = GIFTS.filter(gift => !me.gifts.includes(gift));
  return (fresh.length ? fresh : GIFTS)[Math.floor(Math.random() * (fresh.length || GIFTS.length))];
};

// MARK: The headline is made of letters, and the cat has found out

function loosen(heading) {
  heading.setAttribute("aria-label", heading.textContent);
  heading.innerHTML = heading.textContent.split(" ").map(word => `<span aria-hidden="true">${[...word].map(letter => `<i>${letter}</i>`).join("")}</span>`).join(" ");
}

function bop(x, y) {
  for (const letter of $$(".wobbly i")) {
    const box = letter.getBoundingClientRect(), dx = box.x + box.width / 2 - x, dy = box.y + box.height / 2 - y;
    if (Math.hypot(dx, dy) > 85) continue;
    letter.style.setProperty("--tip", `${Math.sign(dx || 1) * 14}deg`);
    letter.classList.remove("bopped");
    void letter.offsetWidth;
    letter.classList.add("bopped");
    letter.addEventListener("animationend", () => letter.classList.remove("bopped"), { once: true });
  }
}

// MARK: The cat that goes over the page

class HouseCat {
  constructor() {
    this.canvas = $("#cat");
    this.context = this.canvas.getContext("2d");
    this.stage = new Stage();
    this.nook = new Nook();
    this.at = { x: innerWidth * 0.62, y: innerHeight * 0.42 };
    this.last = { ...this.at };
    this.isNapping = false;
    this.visits = 0;
    this.dress();
    this.fit();
    addEventListener("resize", () => this.fit());
    addEventListener("pointermove", event => this.move(event), { passive: true });
    addEventListener("pointerdown", event => this.press(event), true);
    addEventListener("pointerup", () => this.stage.release());
    addEventListener("click", event => {
      if (!this.hasCaught) return;
      this.hasCaught = false;
      event.preventDefault();
      event.stopPropagation();
    }, true);
    // A finger on the cat pets it. Anywhere else it scrolls.
    addEventListener("touchstart", event => {
      const touch = event.touches[0];
      if (this.catches(touch.clientX, touch.clientY)) event.preventDefault();
    }, { passive: false });
    addEventListener("dblclick", event => {
      // That was for the one in the corner.
      if (performance.now() - (this.caught ?? -1e4) < 700) return getSelection()?.removeAllRanges();
      if (event.target.closest("button, input, label, summary, video, .scene, .mac")) return;
      getSelection()?.removeAllRanges();
      this.perform();
    });
    document.addEventListener("visibilitychange", () => { this.then = 0; if (!document.hidden) this.run(); });
  }

  dress() {
    this.stage.look({ coat: me.coat, paw: me.paw, costume, size: innerWidth < 600 ? 0.8 : 1, isCalm: calm.matches });
    this.nook.look({ coat: me.coat, paw: me.paw, costume });
    if (this.nook.isOccupied) this.run();
  }

  catches(x, y) { return this.stage.isShowing && this.stage.catches(x, y) || this.nook.catches(x, y); }

  fit() {
    const width = document.documentElement.clientWidth, height = innerHeight, notch = $(".notch").getBoundingClientRect();
    this.canvas.width = Math.round(width * density());
    this.canvas.height = Math.round(height * density());
    this.canvas.style.width = `${width}px`;
    this.canvas.style.height = `${height}px`;
    this.stage.screen(width, height, { x: notch.x, width: notch.width, height: notch.height });
    this.nook.screen(width, height);
    this.dress();
  }

  move(event) {
    this.at = { x: event.clientX, y: event.clientY };
    this.isPressed = event.buttons !== 0 && event.pointerType === "mouse";
  }

  press(event) {
    this.at = { x: event.clientX, y: event.clientY };
    this.hasCaught = false;
    if (this.nook.catches(event.clientX, event.clientY)) {
      this.hasCaught = true;
      this.caught = performance.now();
      event.preventDefault();
      event.stopPropagation();
      if (this.nook.poke(event.clientX, event.clientY)) this.wake();
      return;
    }
    if (!this.stage.isShowing) return;
    this.hasCaught = this.stage.catches(event.clientX, event.clientY);
    this.stage.poke(event.clientX, event.clientY);
    if (this.hasCaught) { event.preventDefault(); event.stopPropagation(); }
  }

  perform(act, options) {
    if (this.stage.isPlaying || this.isNapping) return false;
    // Never two of them.
    if (this.nook.isOccupied) { this.errand = () => this.perform(act, options); return true; }
    this.gift = options?.gift;
    this.act = act;
    // On a phone there is only one place where it isn't in front of something: the notch.
    const at = options?.isUninvited && innerWidth < 700 ? { x: innerWidth / 2 + 12, y: 110 } : this.at;
    this.stage.perform(act, at.x, at.y, options);
    this.visits += 1;
    document.documentElement.classList.toggle("has-laser", act === "laser");
    this.run();
    return true;
  }

  run() {
    if (this.isRunning || !this.stage.isShowing && this.visits === 0) return;
    this.isRunning = true;
    this.then = 0;
    const frame = now => {
      const { stage, nook } = this, dt = this.then ? Math.min((now - this.then) / 1000, nook.isResting ? 0.2 : 0.05) : 0;
      this.then = now;
      this.step(dt);
      const isBusy = stage.isShowing || this.loose;
      this.isRunning = isBusy || nook.isOccupied && !this.isStill;
      if (this.isRunning && !document.hidden) isBusy || !nook.isResting ? requestAnimationFrame(frame) : setTimeout(() => requestAnimationFrame(frame), 70);
      else this.isRunning = false;
    };
    requestAnimationFrame(frame);
  }

  step(dt) {
    const { stage, context } = this, wasOut = stage.isPlaying, moved = { x: this.at.x - this.last.x, y: this.at.y - this.last.y };
    this.last = { ...this.at };
    // A page can't take your cursor. It can hide it, and drag another one along.
    const held = stage.hold, from = held ? { x: held.x + moved.x, y: held.y + moved.y } : this.at;
    stage.tick(dt, from.x, from.y, this.isPressed);
    if (stage.hold) this.loose = stage.hold;
    else if (this.loose) {
      const dx = this.at.x - this.loose.x, dy = this.at.y - this.loose.y;
      this.loose = Math.hypot(dx, dy) < 4 ? null : { x: this.loose.x + dx * Math.min(dt * 16, 1), y: this.loose.y + dy * Math.min(dt * 16, 1) };
    }
    const root = document.documentElement.classList;
    root.toggle("is-snatched", !!this.loose);
    if (this.nook.isOccupied) {
      this.nook.tick(dt, this.at.x, this.at.y);
      this.nook.happenings.forEach(remember);
      if (!this.nook.isOccupied) this.vacate();
    }
    root.toggle("over-cat", this.catches(this.at.x, this.at.y));
    for (const what of stage.happenings) {
      if (what === "gift") keep(this.gift);
      if (what === "petted") this.fondness = (this.fondness ?? 0) + 1;
      remember(what);
    }
    if (wasOut && !stage.isPlaying) this.left();

    const scale = density();
    context.setTransform(1, 0, 0, 1, 0, 0);
    if (this.box) context.clearRect(...this.box);
    context.setTransform(scale, 0, 0, scale, 0, 0);
    const box = stage.paint(context, scale);
    for (const print of stage.landed(box)) if (!calm.matches) bop(...print);
    if (this.nook.isOccupied) {
      const more = this.nook.paint(context, scale);
      for (const i of [0, 1]) { box[i] = Math.min(box[i], more[i]); box[i + 2] = Math.max(box[i + 2], more[i + 2]); }
    }
    if (this.loose) {
      arrow(context, this.loose.x, this.loose.y);
      box[0] = Math.min(box[0], this.loose.x - 10); box[1] = Math.min(box[1], this.loose.y - 10);
      box[2] = Math.max(box[2], this.loose.x + 30); box[3] = Math.max(box[3], this.loose.y + 40);
    }
    this.box = box[0] === Infinity ? null : [Math.floor(box[0] * scale) - 2, Math.floor(box[1] * scale) - 2, Math.ceil((box[2] - box[0]) * scale) + 4, Math.ceil((box[3] - box[1]) * scale) + 4];
  }

  left() {
    document.documentElement.classList.remove("has-laser", "over-cat");
    const returns = this.stage.returns, { act } = this;
    if (returns) setTimeout(() => { if (!this.stage.isPlaying && !this.isNapping) { this.stage.sequel(this.at.x, this.at.y); this.run(); } }, 450);
    // Petting is a good moment to remember it had something for you.
    else if (this.fondness && act !== "gift" && me.gifts.length < GIFTS.length && !calm.matches) {
      this.fondness = 0;
      setTimeout(() => this.perform("gift", { gift: nextGift(), isUninvited: true }), 900);
    }
    this.rest();
  }

  /// Something to do for no reason. A cat in an app waits minutes; this one has to make an impression.
  rest() {
    clearTimeout(this.timer);
    if (calm.matches) return;
    const pause = this.visits < 3 ? 3.5 + Math.random() * 2 : 16 + Math.random() * 16;
    this.timer = setTimeout(() => {
      if (document.hidden || this.isNapping || isElsewhere()) return this.rest();
      const act = this.visits === 1 ? "wave" : this.visits === 2 ? "tail" : this.visits % 3 === 0 && me.gifts.length < GIFTS.length ? "gift" : "idle";
      if (!this.perform(act, { gift: nextGift(), isUninvited: true })) this.rest();
    }, pause * 1000);
  }

  /// All of it comes out, and lies down in a corner.
  nap() {
    this.isNapping = true;
    this.isStill = calm.matches;
    clearTimeout(this.timer);
    this.stage.clear();
    this.errand = null;
    this.left();
    this.nook.clear();
    this.nook.lie({ isShort: this.knowsTheWay, isCalm: this.isStill, scale: innerWidth < 600 ? 0.5 : 0.62 });
    this.knowsTheWay = true;
    this.visits += 1;
    this.run();
    clearTimeout(this.timer);
    this.timer = setTimeout(() => this.wake(), 3600e3);
    this.label();
    $("#news").textContent = `${name()} is asleep in the corner. Double-click to wake it up.`;
  }

  /// Up, and over the edge. `errand` is for when it is gone.
  wake(errand) {
    if (!this.isNapping) return;
    this.isNapping = false;
    this.errand = errand;
    clearTimeout(this.timer);
    this.nook.leave(true);
    this.label();
    this.run();
  }

  vacate() {
    const { errand } = this;
    this.errand = null;
    if (errand) setTimeout(errand, 150);
    else this.rest();
  }

  label() {
    document.documentElement.classList.toggle("is-napping", this.isNapping);
    const button = $("[data-nap]");
    button.setAttribute("aria-pressed", this.isNapping);
    button.textContent = this.isNapping ? "Wake up" : "Nap for an hour";
  }
}

/// Where another cat is already at it.
let visible = new Set();
const isElsewhere = () => visible.size > 0;

// MARK: Little Macs

class LittleMac {
  /// `script` says who does what; see SCENES.
  constructor(canvas, script) {
    [this.canvas, this.script] = [canvas, script];
    this.context = canvas.getContext("2d");
    this.backdrop = document.createElement("canvas");
    this.stage = new Stage(script.seed ?? 5);
    if (script.bed) this.nook = new Nook();
    this.clock = 0;
    this.clicks = [];
    new ResizeObserver(() => this.fit()).observe(canvas);
    new IntersectionObserver(([entry]) => {
      this.isSeen = entry.isIntersecting;
      visible[this.isSeen ? "add" : "delete"](this);
      if (this.isSeen) this.run();
    }, { threshold: 0.35 }).observe(canvas);
    const place = event => { const box = canvas.getBoundingClientRect(); return { x: (event.clientX - box.x) / this.zoom, y: (event.clientY - box.y) / this.zoom }; };
    canvas.addEventListener("pointermove", event => { if (event.pointerType === "mouse" || this.isHeld) this.guest = place(event); this.isPressed = event.buttons !== 0; });
    canvas.addEventListener("pointerleave", () => { this.guest = null; this.isPressed = false; });
    canvas.addEventListener("pointerdown", event => {
      const at = this.guest = place(event);
      if (this.nook?.catches(at.x, at.y)) return this.nook.poke(at.x, at.y);
      this.isHeld = this.stage.catches(at.x, at.y);
      if (this.isHeld) canvas.setPointerCapture(event.pointerId);
      if (this.stage.isPlaying) this.stage.poke(at.x, at.y);
      else if (this.script.isOpen) this.perform();
      this.clicks.push([at.x, at.y, this.clock]);
    });
    canvas.addEventListener("pointerup", () => { this.stage.release(); this.isHeld = false; });
    canvas.addEventListener("touchstart", event => { const at = place(event.touches[0]); if (this.catches(at.x, at.y)) event.preventDefault(); }, { passive: false });
  }

  catches(x, y) { return this.stage.catches(x, y) || !!this.nook?.catches(x, y); }

  fit() {
    const width = this.canvas.clientWidth, height = this.canvas.clientHeight;
    if (!width || !height) return;
    // Everything is drawn for a screen of this height, and then made to fit.
    this.zoom = height / this.script.height;
    [this.width, this.height] = [width / this.zoom, this.script.height];
    this.density = density() * this.zoom;
    for (const canvas of [this.canvas, this.backdrop]) { canvas.width = Math.round(width * density()); canvas.height = Math.round(height * density()); }
    this.bar = 28;
    this.notch = Math.min(178, this.width * 0.42);
    this.stage.screen(this.width, this.height, { x: (this.width - this.notch) / 2, width: this.notch, height: this.bar });
    this.nook?.screen(this.width, this.height);
    this.dress();
    this.decorate();
    this.paint();
  }

  dress() {
    this.stage.look({ coat: me.coat, paw: me.paw, costume, size: this.script.size ?? 1, isCalm: calm.matches, spot: this.script.spot ?? 0 });
    this.nook?.look({ coat: me.coat, paw: me.paw, costume });
  }

  decorate() {
    const c = this.backdrop.getContext("2d"), { script, width, height } = this;
    c.setTransform(this.density, 0, 0, this.density, 0, 0);
    wallpaper(c, width, height, script.theme);
    for (const window of script.windows(width, height)) appWindow(c, ...window);
    menubar(c, width, { height: this.bar, notch: this.notch, title: script.app, clock: script.clock ?? new Date().toLocaleTimeString("en-GB", { hour: "2-digit", minute: "2-digit" }), isDark: script.theme === "night" });
  }

  perform(act, gift) {
    if (this.stage.isPlaying) return false;
    // With nobody at the mouse it comes from the notch, where the script expects it.
    const at = this.guest || act === "bap" || act === "treat" ? this.pointer() : { x: this.width / 2 + 6, y: 110 };
    this.stage.perform(act, at.x, at.y, { gift, hour: this.script.hour ?? 12 });
    this.isLaser = act === "laser";
    this.run();
    return true;
  }

  pointer() {
    if (this.guest) return this.guest;
    const [x, y] = this.script.hand(this.clock, this.width, this.height);
    return { x, y };
  }

  run() {
    if (this.isRunning) return;
    this.isRunning = true;
    let then = 0;
    const frame = now => {
      const dt = then ? Math.min((now - then) / 1000, 0.05) : 0;
      then = now;
      this.step(dt);
      if (this.isSeen && !document.hidden && !(calm.matches && !this.stage.isShowing)) requestAnimationFrame(frame);
      else this.isRunning = false;
    };
    requestAnimationFrame(frame);
  }

  step(dt) {
    const { script, stage } = this, before = this.clock, wasOut = stage.isPlaying;
    this.clock += dt;
    if (!calm.matches || script.isOpen) {
      if (!script.isOpen && this.clock > script.length) { this.clock = 0; stage.clear(); this.nook?.clear(); this.isAbed = false; this.clicks = []; }
      if (script.bed && !this.isAbed && this.clock > script.bed.time && !stage.isShowing) {
        this.isAbed = true;
        this.nook.lie({ ...script.bed, seed: script.seed });
      }
      for (const [time, act, gift] of script.cues) if (before <= time && this.clock > time && !stage.isPlaying) this.perform(act, gift);
      if (!this.guest) for (const time of script.clicks ?? []) {
        if (before > time || this.clock <= time) continue;
        const at = this.pointer();
        stage.poke(at.x, at.y);
        this.clicks.push([at.x, at.y, time]);
        this.letGo = time + (script.grip ?? 0.12);
      }
      if (this.letGo && this.clock > this.letGo) { stage.release(); this.letGo = 0; }
    }
    const hand = this.pointer(), held = stage.hold;
    stage.tick(dt, held?.x ?? hand.x, held?.y ?? hand.y, this.isPressed && !this.isHeld);
    if (stage.hold) this.loose = stage.hold;
    else if (this.loose) {
      const dx = hand.x - this.loose.x, dy = hand.y - this.loose.y, part = Math.min(dt * 12, 1);
      this.loose = Math.hypot(dx, dy) < 3 ? null : { x: this.loose.x + dx * part, y: this.loose.y + dy * part };
    }
    if (this.nook?.isOccupied) this.nook.tick(dt, hand.x, hand.y);
    for (const what of [...stage.happenings, ...this.nook?.happenings ?? []]) if (this.guest) { if (what !== "gift") remember(what); }
    if (wasOut && !stage.isPlaying && stage.returns) setTimeout(() => { const at = this.pointer(); if (!stage.isPlaying) stage.sequel(at.x, at.y); this.run(); }, 450);
    this.paint();
  }

  paint() {
    const c = this.context;
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.drawImage(this.backdrop, 0, 0);
    if (calm.matches && !this.stage.isShowing && !this.script.isOpen) return this.pose();
    c.setTransform(this.density, 0, 0, this.density, 0, 0);
    this.stage.paint(c, this.density);
    if (this.nook?.isOccupied) this.nook.paint(c, this.density);
    for (const [x, y, time] of this.clicks) ripple(c, x, y, this.clock - time);
    this.clicks = this.clicks.filter(([, , time]) => this.clock - time < 0.5);
    const at = this.loose ?? this.pointer();
    const isLaserOn = this.isLaser && this.stage.isPlaying;
    if (!isLaserOn && (!this.guest || this.loose)) arrow(c, at.x, at.y, this.script.pointerSize ?? 1.3);
    this.canvas.style.cursor = this.guest && (this.loose || isLaserOn) ? "none" : this.guest && this.catches(at.x, at.y) ? "grab" : "";
  }

  /// For those who would rather not see it move.
  pose() {
    const c = this.context, { still } = this.script;
    c.setTransform(this.density, 0, 0, this.density, 0, 0);
    if (this.nook) {
      if (!this.nook.isOccupied) this.nook.lie({ ...this.script.bed, seed: this.script.seed, isCalm: true });
      return void this.nook.paint(c, this.density);
    }
    c.save();
    c.beginPath(); c.rect(0, this.bar, this.width, this.height); c.clip();
    picture(c, this.density, { ...still, coat: me.coat, paw: me.paw, costume, x: this.width / 2, y: this.bar });
    c.restore();
  }
}

/// From one place to the next, the way a hand moves a mouse.
function path(stops) {
  return (t, w, h) => {
    let i = stops.findIndex(([time]) => time > t);
    if (i < 0) i = stops.length;
    const [t0, x0, y0] = stops[Math.max(i - 1, 0)], [t1, x1, y1] = stops[Math.min(i, stops.length - 1)];
    const p = t1 > t0 ? Math.min(Math.max((t - t0) / (t1 - t0), 0), 1) : 1, e = p * p * (3 - 2 * p), arc = Math.sin(p * Math.PI) * 0.018;
    const at = v => typeof v === "function" ? v(w, h) : v;
    const a = [at(x0), at(y0)], b = [at(x1), at(y1)];
    // A hand is never quite still.
    return [a[0] + (b[0] - a[0]) * e + arc * (b[1] - a[1]) * 3 + Math.sin(t * 1.7) * 1.6, a[1] + (b[1] - a[1]) * e - arc * (b[0] - a[0]) * 3 + Math.cos(t * 1.3) * 1.6];
  };
}
const mid = dx => w => w / 2 + dx;

const SCENES = {
  morning: { theme: "morning", app: "Mail", clock: "8:57", height: 330, length: 10.5, seed: 21, still: { act: "wave", time: 1.4 },
    windows: (w, h) => [[w * 0.05, 86, Math.min(w * 0.42, 330), 260, { title: "Inbox", kind: "mail", s: 11 }]],
    hand: path([[0, mid(150), 280], [1.4, mid(150), 270], [2.6, mid(14), 128], [6, mid(16), 126], [7.5, mid(170), 260]]),
    cues: [[0.7, "wave"]], clicks: [2.9, 3.9] },
  boop: { theme: "noon", app: "Sheets", clock: "10:20", height: 330, length: 8.5, seed: 8, still: { act: "bap", time: 1.2, look: [30, 150] },
    windows: (w, h) => [[w * 0.09, 74, w * 0.82, 300, { title: "Budget", kind: "sheet", s: 11.5 }]],
    hand: path([[0, mid(-90), 250], [1, mid(34), 186], [5, mid(38), 182], [6.5, mid(-60), 260]]), cues: [[1.35, "bap"]], clicks: [1.1, 1.28] },
  lunch: { theme: "tea", app: "Notes", clock: "13:05", height: 330, length: 10.5, seed: 3, still: { act: "peekaboo", time: 2.6 },
    windows: (w, h) => [[w * 0.07, 150, Math.min(w * 0.5, 230), 156, { title: "Notes", kind: "notes", s: 11.5 }]],
    hand: path([[0, mid(110), 250], [0.8, mid(46), 170], [1.6, mid(46), 170], [2.6, mid(150), 262]]), cues: [[1, "treat"]] },
  heist: { theme: "morning", app: "Mail", clock: "15:40", height: 330, length: 9.5, seed: 12, still: { act: "toes", time: 1.2 },
    windows: (w, h) => [[w * 0.09, 120, Math.min(w * 0.44, 340), 190, { title: "New message", kind: "letter", s: 11.5, typed: 0.72 }]],
    hand: path([[0, w => w * 0.3, 240], [2, w => w * 0.62, 250], [3.2, mid(26), 145], [3.8, mid(24), 122], [6.5, mid(120), 230]]), cues: [[0.8, "snatch"]] },
  present: { theme: "dusk", app: "Sheets", clock: "17:12", height: 330, length: 10, seed: 4, still: { act: "gift", gift: "key", time: 2 },
    windows: (w, h) => [[w * 0.52, 96, Math.min(w * 0.42, 320), 200, { title: "Budget", kind: "sheet", s: 10.5 }]],
    hand: path([[0, mid(140), 250], [2.6, mid(120), 240], [3.8, mid(9), 205], [5, mid(11), 205], [6.6, mid(130), 270]]), cues: [[0.8, "gift", "button"]], clicks: [4.1] },
  bedtime: { theme: "night", app: "Mail", clock: "23:08", height: 330, length: 37, bed: { time: 5.4, nap: "roll", scale: 0.8 }, seed: 6, hour: 23, still: { act: "yawn", time: 2.6 },
    windows: (w, h) => [[w * 0.12, 196, w * 0.76, 200, { title: "New message", kind: "letter", s: 11.5, typed: 0.35 }]],
    hand: path([[0, mid(90), 230], [3, mid(70), 215], [5, mid(66), 205], [7, mid(-120), 150]]), cues: [[0.9, "yawn"]] },
};

const STUDIO = { theme: "morning", app: "Mail", height: 470, length: Infinity, seed: 9, isOpen: true, cues: [], still: { act: "peekaboo", time: 2.6 },
  windows: (w, h) => [[w * 0.05, 168, w * 0.36, 236, { title: "Inbox", kind: "mail", s: 12 }], [w * 0.63, 236, w * 0.31, 168, { title: "Notes", kind: "notes", s: 12, isFront: false }]],
  hand: path([[0, mid(60), 220]]) };

// MARK: Pictures

function drawing(canvas, width, height, draw) {
  const scale = density();
  canvas.width = Math.round(width * scale);
  canvas.height = Math.round(height * scale);
  const context = canvas.getContext("2d");
  context.setTransform(scale, 0, 0, scale, 0, 0);
  draw(context, scale);
}

function choices(place, kind, names, draw) {
  place.replaceChildren(...Object.entries(names).map(([value, title]) => {
    const label = document.createElement("label"), input = document.createElement("input"), canvas = document.createElement("canvas");
    label.className = "swatch";
    label.title = title;
    Object.assign(input, { type: "radio", name: kind, value, checked: me[kind] === value });
    input.setAttribute("aria-label", title);
    draw(canvas, value);
    label.append(input, canvas);
    return label;
  }));
}

// MARK: The portrait on the certificate

class Portrait {
  constructor(canvas) {
    this.canvas = canvas;
    this.stage = new Stage(31);
    this.at = { x: 160, y: 120 };
    addEventListener("pointermove", event => { const box = canvas.getBoundingClientRect(); this.at = { x: (event.clientX - box.x) / this.zoom, y: (event.clientY - box.y) / this.zoom }; }, { passive: true });
    new ResizeObserver(() => this.fit()).observe(canvas);
    new IntersectionObserver(([entry]) => {
      this.isSeen = entry.isIntersecting;
      visible[this.isSeen ? "add" : "delete"](this);
      if (this.isSeen) this.run();
    }, { threshold: 0.3 }).observe(canvas);
  }

  fit() {
    const { clientWidth: width, clientHeight: height } = this.canvas;
    if (!width) return;
    this.zoom = Math.min(width, height * 1.1) / 250;
    [this.width, this.height] = [width / this.zoom, height / this.zoom];
    this.density = density() * this.zoom;
    this.canvas.width = Math.round(width * density());
    this.canvas.height = Math.round(height * density());
    this.stage.screen(this.width, this.height);
    this.dress();
    this.paint();
  }

  dress() { this.stage.look({ coat: me.coat, paw: me.paw, costume, size: 1.25, isCalm: calm.matches }); if (!this.stage.isShowing) this.paint(); }

  face(mood) {
    this.stage.clear();
    this.stage.performFrom("bottom", this.width / 2, this.height, mood, this.at.x, this.at.y);
    this.run();
  }

  run() {
    if (this.isRunning) return;
    this.isRunning = true;
    let then = 0;
    const frame = now => {
      const dt = then ? Math.min((now - then) / 1000, 0.05) : 0;
      then = now;
      if (!this.stage.isShowing && !calm.matches) this.face("peekaboo");
      this.stage.tick(dt, this.at.x, this.at.y);
      this.paint();
      if (this.isSeen && !document.hidden && !calm.matches) requestAnimationFrame(frame);
      else this.isRunning = false;
    };
    requestAnimationFrame(frame);
  }

  paint() {
    if (!this.density) return;
    const c = this.canvas.getContext("2d");
    c.setTransform(this.density, 0, 0, this.density, 0, 0);
    wallpaper(c, this.width, this.height, "morning");
    if (calm.matches) picture(c, this.density, { act: "peekaboo", edge: "bottom", time: 2.7, look: [0, 200], coat: me.coat, paw: me.paw, costume, size: 1.25, x: this.width / 2, y: this.height });
    else this.stage.paint(c, this.density);
  }
}

/// Under the notch, for those who would rather not see it come out.
function sitStill() {
  const canvas = Object.assign(document.createElement("canvas"), { className: "still" });
  canvas.setAttribute("aria-hidden", "true");
  $(".hero").append(canvas);
  drawing(canvas, 320, 200, (c, scale) => picture(c, scale, { act: "peekaboo", time: 2.7, look: [20, 170], coat: me.coat, paw: me.paw, costume, x: 160, y: 0 }));
}

// MARK: Setting up

function furnish() {
  $(".shelf").replaceChildren(...GIFTS.map(gift => {
    const slot = document.createElement("li"), canvas = document.createElement("canvas");
    slot.dataset.gift = gift;
    drawing(canvas, 96, 96, (c, scale) => giftPicture(c, scale, { gift, size: 1.45, x: 48, y: 48 }));
    slot.append(canvas, document.createElement("span"));
    return slot;
  }));
  choices($(".coats"), "coat", COAT_NAMES, (canvas, coat) => drawing(canvas, 80, 80, (c, scale) =>
    picture(c, scale, { act: "peekaboo", edge: "bottom", time: 2.7, look: [0, 200], coat, size: 0.5, x: 40, y: 69, shadow: 0.12 })));
  const paws = () => choices($(".paws"), "paw", PAW_NAMES, (canvas, paw) => drawing(canvas, 80, 96, (c, scale) =>
    pawPicture(c, scale, { coat: me.coat, paw, at: [0, 92], wrist: 0.06, splay: 0.45, edge: "bottom", size: 0.72, x: 40, y: 108, shadow: 0.12 })));
  paws();
  $(".tricks").replaceChildren(...Object.entries(TRICKS).map(([act, title]) => Object.assign(document.createElement("button"), { type: "button", textContent: title, value: act })));
  return { paws };
}

function toyIcons() {
  for (const canvas of $$("[data-toy-icon]")) drawing(canvas, 64, 48, (c, scale) => TOYS[canvas.dataset.toyIcon](c, scale));
}

const TOYS = {
  /// As it is before anybody gets to it.
  treat: (c, scale) => picture(c, scale, { act: "treat", coat: me.coat, time: 0.35, look: [0, 120], x: 32, y: 24 - 120 * 1.05, size: 1.05, shadow: 0.15 }),
  yarn(c) {
    c.lineCap = "round";
    c.strokeStyle = "#2b6f6c"; c.lineWidth = 2.6;
    c.beginPath(); c.moveTo(40, 39); c.bezierCurveTo(48, 46, 54, 36, 62, 41); c.stroke();
    c.fillStyle = "#3f9d95"; c.lineWidth = 3;
    c.beginPath(); c.arc(30, 24, 18, 0, 7); c.fill(); c.stroke();
    c.save(); c.clip();
    c.strokeStyle = "#7cc9bf"; c.lineWidth = 1.7;
    for (const [x, y, from, to, radii] of [[14, 36, -1.5, 0.3, [13, 18, 23]], [50, 30, 2.4, 4.2, [17, 22, 27]], [28, 2, 0.5, 2.6, [15, 20]]])
      for (const radius of radii) { c.beginPath(); c.arc(x, y, radius, from, to); c.stroke(); }
    c.restore();
  },
  laser(c) {
    for (const [radius, alpha] of [[15, 0.16], [9, 0.3], [4.5, 1]]) { c.fillStyle = `rgba(255,42,60,${alpha})`; c.beginPath(); c.arc(32, 24, radius, 0, 7); c.fill(); }
  },
};

function shop(portrait) {
  $("[data-price]").textContent = SHOP.price;
  const buy = $("[data-buy]");
  if (SHOP.url) buy.href = SHOP.url;
  buy.addEventListener("pointerenter", () => { if (!calm.matches) portrait?.face("yawn"); }, { once: true });
  buy.addEventListener("click", event => {
    if (SHOP.url) return;
    event.preventDefault();
    const card = $(".certificate");
    card.classList.remove("is-stamped");
    void card.offsetWidth;
    card.classList.add("is-stamped");
    $("#news").textContent = `Stamped. ${name()} is reserved for you.`;
  });
  const isMac = /Mac/.test(navigator.userAgentData?.platform ?? navigator.platform) && navigator.maxTouchPoints < 2;
  $(".elsewhere").hidden = isMac;
  $("[data-share]").addEventListener("click", async event => {
    const link = location.href.split("#")[0];
    try {
      if (navigator.share) return await navigator.share({ title: document.title, url: link });
      await navigator.clipboard.writeText(link);
      event.target.textContent = "Link copied";
    } catch { /* changed their mind */ }
  });
}

function film() {
  const movie = $("#movie"), frame = $(".film .screen");
  $(".sound").addEventListener("click", () => {
    movie.currentTime = 0;
    movie.muted = false;
    movie.loop = false;
    movie.controls = true;
    frame.classList.add("is-loud");
    movie.play();
  });
  movie.addEventListener("ended", () => { movie.muted = true; movie.controls = false; frame.classList.remove("is-loud"); });
  if (calm.matches) return;
  new IntersectionObserver(([entry]) => {
    if (entry.isIntersecting) movie.play().catch(() => {});
    else movie.pause();
    visible[entry.intersectionRatio > 0.6 ? "add" : "delete"](movie);
  }, { threshold: [0.3, 0.65] }).observe(movie);
}

function clock() {
  const now = new Date();
  $(".clock").textContent = now.toLocaleTimeString("en-GB", { hour: "numeric", minute: "2-digit" });
  setTimeout(clock, 60500 - now.getSeconds() * 1000);
}

async function start() {
  loosen($(".wobbly"));
  clock();
  film();
  rename();
  $("#name").value = me.name;
  $("#name").placeholder = NAME;
  const waiting = document.title;
  document.addEventListener("visibilitychange", () => { document.title = document.hidden ? `${name()} is waiting for you` : waiting; });
  $(".settings").addEventListener("submit", event => { event.preventDefault(); $("#name").blur(); });
  $("#name").addEventListener("input", event => { me.name = event.target.value; save(); rename(); });

  try { await wake(); } catch (error) { console.error(error); return shop(); }

  const { paws } = furnish();
  toyIcons();
  readDiary();
  const cat = new HouseCat(), macs = Object.entries(SCENES).map(([scene, script]) => {
    const card = $(`[data-scene="${scene}"]`);
    return new LittleMac($("canvas", card), script);
  });
  await document.fonts.ready;
  const studio = new LittleMac($("#studio"), STUDIO), portrait = new Portrait($("#portrait"));
  macs.forEach(mac => mac.fit());
  shop(portrait);
  drawing($(".stamp"), 150, 150, (c, scale) => {
    c.strokeStyle = c.fillStyle = "#d8453f";
    c.lineWidth = 6;
    c.beginPath(); c.arc(75, 75, 68, 0, 7); c.stroke();
    c.lineWidth = 2;
    c.beginPath(); c.arc(75, 75, 60, 0, 7); c.stroke();
    c.beginPath(); c.ellipse(75, 92, 25, 20, 0, 0, 7); c.fill();
    for (const [x, y, turn] of [[41, 72, -0.45], [62, 49, -0.12], [88, 49, 0.12], [109, 72, 0.45]]) { c.beginPath(); c.ellipse(x, y, 10, 14, turn, 0, 7); c.fill(); }
  });

  $(".settings").addEventListener("change", event => {
    const { name: kind, value } = event.target;
    if (kind !== "coat" && kind !== "paw") return;
    me[kind] = value;
    save();
    rename();
    if (kind === "coat") paws();
    [cat, studio, portrait, ...macs].forEach(one => one.dress());
    if (!studio.stage.isPlaying) studio.perform(kind === "coat" ? "peekaboo" : "wave");
  });
  const ask = async (act, gift) => {
    if (studio.stage.isPlaying) { studio.stage.clear(); await wait(0.05); }
    studio.perform(act, gift);
  };
  $(".tricks").addEventListener("click", event => { if (event.target.value) ask(event.target.value); });
  for (const button of $$("[data-play]")) button.addEventListener("click", () => ask(button.dataset.play));
  for (const button of $$("[data-toy]")) button.addEventListener("click", () => {
    $("#tray").hidePopover();
    const play = () => cat.perform(button.dataset.toy, { isUninvited: true });
    if (cat.isNapping) return cat.wake(play);
    cat.stage.clear();
    play();
  });
  $("[data-nap]").addEventListener("click", () => { $("#tray").hidePopover(); cat.isNapping ? cat.wake(() => cat.perform("yawn", { isUninvited: true })) : cat.nap(); });
  calm.addEventListener("change", () => [cat, studio, portrait, ...macs].forEach(one => one.dress()));

  new IntersectionObserver(([entry], watch) => {
    if (!entry.isIntersecting || calm.matches || !cat.perform("yawn", { isUninvited: true })) return;
    watch.disconnect();
  }, { threshold: [0.5, 0.75, 0.95] }).observe($(".goodnight"));

  await wait(0.7);
  if (!calm.matches) cat.perform("peekaboo", { isUninvited: true });
  else sitStill();
  // For the film and for tests.
  window.house = { cat, studio, macs, portrait };
}

start();
