// Somebody's Mac, in the cat's own drawing style. The page and the film share it.

const ink = "#4a2c4d", paper = "#fffaf0", plum = "#4a2236";

export const THEMES = {
  morning: { sky: ["#a9d6f5", "#dff1fb"], far: "#a5d6b4", near: "#7cc096", sun: [0.78, 0.4, "#fff3c4"], clouds: "#ffffff" },
  noon: { sky: ["#8fd0ee", "#fdf0c8"], far: "#c9dc8c", near: "#9ec76b", sun: [0.24, 0.3, "#fff6cf"], clouds: "#ffffff" },
  tea: { sky: ["#ffd9a8", "#fff0d2"], far: "#efb489", near: "#dc9270", sun: [0.7, 0.45, "#fffbe6"], clouds: "#fff6e6" },
  dusk: { sky: ["#f29a9a", "#ffd3a6"], far: "#b9759b", near: "#8f5688", sun: [0.3, 0.62, "#fff0c9"], clouds: "#ffd9c9" },
  night: { sky: ["#2b2552", "#56407c"], far: "#3a2f66", near: "#2a224d", moon: [0.76, 0.27, "#fbeeb8"], stars: true },
};

/// A little darker, and a little towards plum: the line around something.
function line(hex, amount = 0.42) {
  const [a, b] = [hex, plum].map(h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)));
  return `rgb(${a.map((v, i) => Math.round(v + (b[i] - v) * amount)).join()})`;
}

function blob(c, points) {
  c.beginPath();
  points.forEach(([x, y, r]) => { c.moveTo(x + r, y); c.arc(x, y, r, 0, Math.PI * 2); });
}

function cloud(c, x, y, s, fill, edge) {
  const puffs = [[0, 0, 20], [24, -13, 25], [54, -5, 21], [76, 5, 14]].map(([a, b, r]) => [x + a * s, y + b * s, r * s]);
  const base = () => { c.moveTo(x - 20 * s, y); c.roundRect(x - 20 * s, y - 2 * s, 110 * s, 21 * s, 10 * s); };
  c.lineWidth = 3;
  c.strokeStyle = edge;
  blob(c, puffs); base(); c.stroke();
  c.fillStyle = fill;
  blob(c, puffs); base(); c.fill();
}

export function wallpaper(c, w, h, name) {
  const t = THEMES[name];
  const sky = c.createLinearGradient(0, 0, 0, h);
  sky.addColorStop(0, t.sky[0]);
  sky.addColorStop(1, t.sky[1]);
  c.fillStyle = sky;
  c.fillRect(0, 0, w, h);
  if (t.stars) {
    c.fillStyle = "#f6e9c9";
    for (let i = 0; i < 46; i++) {
      const x = (i * 0.6180339 % 1) * w, y = (i * 0.7548776 % 1) * h * 0.72;
      c.globalAlpha = 0.35 + (i * 0.37 % 0.6);
      c.beginPath(); c.arc(x, y, i % 7 ? 1.3 : 2.4, 0, Math.PI * 2); c.fill();
    }
    c.globalAlpha = 1;
  }
  const lamp = t.sun ?? t.moon, r = Math.min(w, h) * 0.085;
  if (lamp) {
    const [x, y, color] = [lamp[0] * w, lamp[1] * h, lamp[2]];
    c.fillStyle = color;
    c.strokeStyle = line(t.sky[0], 0.2);
    c.lineWidth = 2;
    c.beginPath();
    if (t.moon) { c.arc(x, y, r, 0.38, 4.72); c.quadraticCurveTo(x - r * 0.42, y + r * 0.42, x + r * Math.cos(0.38), y + r * Math.sin(0.38)); }
    else c.arc(x, y, r, 0, Math.PI * 2);
    c.fill();
  }
  if (t.clouds) {
    const s = Math.min(w, h * 1.7) / 620, edge = line(t.sky[0], 0.18);
    cloud(c, w * 0.1, h * 0.36, s * 1.1, t.clouds, edge);
    cloud(c, w * 0.62, h * 0.24, s * 0.8, t.clouds, edge);
  }
  const hill = (fill, points) => {
    c.beginPath();
    c.moveTo(-10, h + 10);
    c.lineTo(-10, points[0] * h);
    c.bezierCurveTo(w * 0.22, points[1] * h, w * 0.4, points[2] * h, w * 0.58, points[3] * h);
    c.bezierCurveTo(w * 0.74, points[4] * h, w * 0.88, points[5] * h, w + 10, points[6] * h);
    c.lineTo(w + 10, h + 10);
    c.fillStyle = fill; c.fill();
    c.strokeStyle = line(fill, 0.3); c.lineWidth = 2; c.stroke();
  };
  hill(t.far, [0.72, 0.56, 0.72, 0.78, 0.83, 0.62, 0.66]);
  hill(t.near, [0.93, 0.84, 0.78, 0.84, 0.9, 0.94, 0.82]);
}

export function menubar(c, w, { height = 26, notch = 150, title = "Mail", clock = "8:57", isDark = false } = {}) {
  c.fillStyle = isDark ? "rgba(32,26,58,.72)" : "rgba(255,250,240,.82)";
  c.fillRect(0, 0, w, height);
  c.fillStyle = isDark ? "#f3e9dc" : ink;
  c.textBaseline = "middle";
  c.font = `700 ${height * 0.5}px "Zen Maru Gothic"`;
  c.textAlign = "left";
  const y = height * 0.52;
  c.fillText(title, height * 0.75, y);
  if (w > 520) {
    c.font = `500 ${height * 0.5}px "Zen Maru Gothic"`;
    let x = height * 0.75 + title.length * height * 0.3 + height * 0.9;
    for (const item of w > 760 ? ["File", "Edit", "View"] : ["File"]) { c.fillText(item, x, y); x += height * 1.7; }
  }
  c.font = `500 ${height * 0.5}px "Zen Maru Gothic"`;
  c.textAlign = "right";
  c.fillText(clock, w - height * 0.6, y);
  pawGlyph(c, w - height * 0.6 - c.measureText(clock).width - height * 0.95, y - height * 0.32, height * 0.64);
  if (notch) {
    const x = (w - notch) / 2, r = height * 0.36;
    c.fillStyle = "#000";
    c.beginPath();
    c.moveTo(x - r * 0.6, 0);
    c.quadraticCurveTo(x, 0, x, r * 0.6);
    c.lineTo(x, height - r);
    c.quadraticCurveTo(x, height, x + r, height);
    c.lineTo(x + notch - r, height);
    c.quadraticCurveTo(x + notch, height, x + notch, height - r);
    c.lineTo(x + notch, r * 0.6);
    c.quadraticCurveTo(x + notch, 0, x + notch + r * 0.6, 0);
    c.fill();
    c.fillStyle = "#1d2338";
    c.beginPath(); c.arc(w / 2, height / 2, height * 0.13, 0, Math.PI * 2); c.fill();
  }
}

export function pawGlyph(c, x, y, size) {
  const s = size / 24;
  c.beginPath();
  c.ellipse(x + 12 * s, y + 16.4 * s, 6.2 * s, 5.2 * s, 0, 0, Math.PI * 2);
  for (const [a, b, r, q, turn] of [[4.2, 10.8, 2.2, 2.9, -0.42], [9, 6, 2.3, 3.2, -0.12], [15, 6, 2.3, 3.2, 0.12], [19.8, 10.8, 2.2, 2.9, 0.42]]) {
    c.moveTo(x + a * s, y + b * s);
    c.ellipse(x + a * s, y + b * s, r * s, q * s, turn, 0, Math.PI * 2);
  }
  c.fill();
}

/// A window with something to do in it. `s` is the size of its text.
export function appWindow(c, x, y, w, h, { title, kind, s = 13, isFront = true, typed = 1 }) {
  const bar = s * 2.1, r = s * 1.05, edge = "#a98792";
  c.save();
  c.shadowColor = "rgba(60,30,70,.28)";
  c.shadowBlur = s * 2.6 * c.getTransform().a;
  c.shadowOffsetY = s * 0.9 * c.getTransform().a;
  c.fillStyle = paper;
  c.beginPath(); c.roundRect(x, y, w, h, r); c.fill();
  c.restore();
  c.save();
  c.beginPath(); c.roundRect(x, y, w, h, r); c.clip();
  c.fillStyle = "#f6ebdc";
  c.fillRect(x, y, w, bar);
  c.fillStyle = edge;
  c.fillRect(x, y + bar, w, 1.5);
  ["#f2857d", "#f5c65b", "#8fc97e"].forEach((dot, i) => {
    c.fillStyle = isFront ? dot : "#dccfc6";
    c.beginPath(); c.arc(x + s * (1.15 + i * 1.25), y + bar / 2, s * 0.38, 0, Math.PI * 2); c.fill();
  });
  c.fillStyle = ink;
  c.textAlign = "center";
  c.textBaseline = "middle";
  c.font = `700 ${s}px "Zen Maru Gothic"`;
  c.fillText(title, x + w / 2, y + bar / 2 + 1, w - s * 9);
  c.beginPath(); c.rect(x, y + bar + 1.5, w, h); c.clip();
  CONTENTS[kind]?.(c, x + s, y + bar + s * 0.9, w - s * 2, h - bar - s, s, typed);
  c.restore();
  c.strokeStyle = edge;
  c.lineWidth = 1.5;
  c.beginPath(); c.roundRect(x, y, w, h, r); c.stroke();
}

function text(c, string, x, y, size, { weight = 500, color = ink, align = "left", most } = {}) {
  c.font = `${weight} ${size}px "Zen Maru Gothic"`;
  c.fillStyle = color;
  c.textAlign = align;
  c.textBaseline = "alphabetic";
  c.fillText(string, x, y, most);
}

const soft = "#8a6f82", rule = "#ecdfd2";

const CONTENTS = {
  mail(c, x, y, w, h, s) {
    [["Anna", "Lunch on Friday?", "The place with the dumplings"], ["Post", "Your parcel arrives today", "Between 9 and 18, somehow"], ["Jonas", "Re: Re: Re: slides", "Final version, this time really"],
      ["Mum", "Photo of the garden", "Look how big the tomatoes are"], ["Team", "Meeting moved to 15:30", "Same room, same biscuits"], ["Library", "Two books are due", "One of them is about cats"]].forEach(([who, what, more], i) => {
      const top = y + i * s * 3.3;
      if (i === 1) { c.fillStyle = "#ffe3bd"; c.beginPath(); c.roundRect(x - s * 0.5, top - s * 0.35, w + s, s * 3.1, s * 0.6); c.fill(); }
      c.fillStyle = i < 2 ? "#ff994d" : "transparent";
      c.beginPath(); c.arc(x + s * 0.3, top + s * 0.72, s * 0.26, 0, Math.PI * 2); c.fill();
      text(c, who, x + s, top + s * 1.05, s, { weight: 700 });
      text(c, what, x + s * 6, top + s * 1.05, s, { weight: 700, most: w - s * 6 });
      text(c, more, x + s * 6, top + s * 2.3, s * 0.92, { color: soft, most: w - s * 6 });
    });
  },
  sheet(c, x, y, w, h, s) {
    const rows = [["", "January", "February", "March"], ["Rent", "840", "840", "840"], ["Groceries", "312", "287", "305"], ["Coffee", "64", "71", "88"], ["Trains", "49", "49", "49"], ["Cat food", "0", "0", "0"], ["Left over", "185", "203", "168"]];
    const col = w / 4;
    rows.forEach((row, r) => {
      const top = y + r * s * 2.1;
      c.fillStyle = r === 0 ? "#dfeedd" : r % 2 ? "#fff" : "#fbf4e8";
      c.fillRect(x - s, top - s * 0.2, w + s * 2, s * 2.1);
      c.fillStyle = rule;
      c.fillRect(x - s, top + s * 1.9, w + s * 2, 1);
      row.forEach((cell, i) => text(c, cell, i ? x + col * (i + 1) - s * 0.4 : x, top + s * 1.2, s, { weight: r === 0 || i === 0 || r === 6 ? 700 : 500, align: i ? "right" : "left", most: col - s * 0.6 }));
    });
  },
  notes(c, x, y, w, h, s) {
    text(c, "To do", x, y + s * 1.5, s * 1.6, { weight: 700 });
    [["Water the plants", true], ["Call the dentist", false], ["Finish the slides", false], ["Get a cat", true]].forEach(([what, isDone], i) => {
      const top = y + s * 2.9 + i * s * 2.1;
      c.strokeStyle = soft; c.lineWidth = s * 0.13;
      c.fillStyle = isDone ? "#ff994d" : "#fff";
      c.beginPath(); c.roundRect(x, top, s * 1.15, s * 1.15, s * 0.35); c.fill(); c.stroke();
      if (isDone) { c.strokeStyle = "#fff"; c.lineWidth = s * 0.2; c.beginPath(); c.moveTo(x + s * 0.28, top + s * 0.6); c.lineTo(x + s * 0.52, top + s * 0.85); c.lineTo(x + s * 0.92, top + s * 0.34); c.stroke(); }
      text(c, what, x + s * 1.9, top + s * 0.98, s * 1.08, { color: isDone ? soft : ink, most: w - s * 2 });
    });
  },
  letter(c, x, y, w, h, s, typed) {
    text(c, "To: Anna", x, y + s, s, { color: soft });
    c.fillStyle = rule; c.fillRect(x - s, y + s * 1.8, w + s * 2, 1);
    const lines = ["Hi Anna,", "", "Friday sounds great. I’ll be there", "at half past twelve, unless", "something comes up. Lately", "something keeps coming up."];
    let left = Math.round(lines.join("").length * typed), last = [x, y + s * 3.4];
    lines.forEach((full, i) => {
      const part = full.slice(0, Math.max(left, 0)), top = y + s * 3.6 + i * s * 1.65;
      left -= full.length;
      text(c, part, x, top, s * 1.08, { most: w });
      if (part) { last = [x + Math.min(c.measureText(part).width, w), top]; }
    });
    c.fillStyle = "#ff7a2b";
    c.fillRect(last[0] + 2, last[1] - s, 2, s * 1.25);
  },
};

export function cursor(c, x, y, size = 1, press = 0) {
  c.save();
  c.translate(x, y);
  c.scale(size * (1 - press * 0.12), size * (1 - press * 0.12));
  c.shadowColor = "rgba(30,15,50,.35)";
  c.shadowBlur = 4 * c.getTransform().a;
  c.shadowOffsetY = 1.5 * c.getTransform().a;
  const arrow = () => { c.beginPath(); c.moveTo(0, 0); c.lineTo(0, 17); c.lineTo(3.9, 13.4); c.lineTo(6.5, 19.4); c.lineTo(9.1, 18.3); c.lineTo(6.6, 12.5); c.lineTo(12, 12.2); c.closePath(); };
  c.lineJoin = "round";
  arrow(); c.lineWidth = 3; c.strokeStyle = "#fff"; c.stroke();
  c.shadowColor = "transparent";
  arrow(); c.fillStyle = "#1b1420"; c.fill();
  c.restore();
}

/// What shows where somebody clicks.
export function ripple(c, x, y, age) {
  if (age < 0 || age > 0.45) return;
  c.save();
  c.globalAlpha = 1 - age / 0.45;
  c.strokeStyle = "#fff";
  c.lineWidth = 3;
  c.beginPath(); c.arc(x, y, 6 + age * 60, 0, Math.PI * 2); c.stroke();
  c.restore();
}
