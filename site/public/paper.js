// The privacy page: the cat looks in, and can be made to forget.
import { wake, picture } from "./cat.js?3";

const $ = query => document.querySelector(query);
const memory = () => { try { return JSON.parse(localStorage.getItem("cat")) ?? {}; } catch { return {}; } };

function forget() {
  try { localStorage.removeItem("cat"); } catch { /* then there was nothing to forget */ }
  $("[role=status]").textContent = "Have we met?";
  show();
}

/// Your cat, looking down at the page.
let canvas;
async function show() {
  await wake();
  if (!canvas) {
    canvas = Object.assign(document.createElement("canvas"), { className: "still" });
    canvas.setAttribute("aria-hidden", "true");
    $("main").append(canvas);
  }
  const scale = Math.min(devicePixelRatio || 1, 2.5), context = canvas.getContext("2d"), { coat, paw } = memory();
  canvas.width = 320 * scale;
  canvas.height = 200 * scale;
  context.setTransform(scale, 0, 0, scale, 0, 0);
  picture(context, scale, { act: "peekaboo", time: 2.7, look: [20, 170], coat, paw, x: 160, y: 0 });
}

if ($("[data-forget]")) {
  $(".forget").hidden = false;
  $("[data-forget]").addEventListener("click", forget);
}
show();
