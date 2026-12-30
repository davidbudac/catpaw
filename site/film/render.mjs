// Renders the film: node render.mjs [--name Tommi] [--quick]. `--only yarn,heist` leaves
// just the frames of those scenes, ten a second, in .work/only. Needs `npm install` in this folder, and Chrome.
import { createServer } from "node:http";
import { readFile, mkdir, writeFile, rm } from "node:fs/promises";
import { execFileSync } from "node:child_process";
import { extname, join, resolve } from "node:path";
import { chromium } from "playwright-core";
import ffmpeg from "ffmpeg-static";

const option = name => { const i = process.argv.indexOf(`--${name}`); return i < 0 ? null : process.argv[i + 1]; };
const only = option("only")?.split(","), isQuick = process.argv.includes("--quick"), name = option("name") ?? "Tommi", site = resolve(import.meta.dirname, ".."), work = join(import.meta.dirname, ".work"), frames = join(work, only ? "only" : "frames");
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".woff2": "font/woff2" };
const server = createServer(async (request, response) => {
  try {
    const path = join(site, decodeURIComponent(new URL(request.url, "http://x").pathname));
    if (!path.startsWith(site)) throw 0;
    const data = await readFile(path);
    response.writeHead(200, { "content-type": types[extname(path)] ?? "application/octet-stream" }).end(data);
  } catch { response.writeHead(404).end(); }
}).listen(0, "127.0.0.1");
await new Promise(done => server.once("listening", done));
const url = `http://127.0.0.1:${server.address().port}/film/film.html?still&name=${encodeURIComponent(name)}`;

await rm(frames, { recursive: true, force: true });
await mkdir(frames, { recursive: true });
const browser = await chromium.launch({ channel: "chrome" });
const open = async () => {
  const page = await browser.newPage();
  page.on("pageerror", error => { console.error(error); process.exitCode = 1; });
  await page.goto(url);
  await page.waitForFunction(() => window.film);
  await page.evaluate(() => film.ready());
  return page;
};
const first = await open(), { FPS, LENGTH, scenes } = await first.evaluate(() => ({ FPS: film.FPS, LENGTH: film.LENGTH, scenes: film.scenes }));
const every = only ? 6 : isQuick ? 15 : 1, sounds = [], queue = scenes.map((scene, i) => ({ ...scene, i })).filter(scene => !only || only.includes(scene.id)).sort((a, b) => b.length - a.length);
await Promise.all(Array.from({ length: 6 }, async (_, n) => {
  const page = n ? await open() : first;
  for (let scene; (scene = queue.shift());) {
    await page.evaluate(i => film.begin(i), scene.i);
    const count = Math.round(scene.length * FPS), offset = Math.round(scene.from * FPS);
    for (let k = 0; k < count; k += every) {
      const frame = await page.evaluate(every => { for (let i = 1; i < every; i++) film.next(false); return film.next(); }, every);
      await writeFile(join(frames, `${only ? `${scene.id}-` : ""}${String(Math.floor((only ? k : offset + k) / every)).padStart(5, "0")}.jpg`), Buffer.from(frame.slice(23), "base64"));
    }
    sounds.push(...await page.evaluate(() => film.sounds()));
    console.log(scene.id);
  }
}));
await browser.close();
server.close();
sounds.sort((a, b) => a.at - b.at);
if (only) { console.log(sounds.filter(({ what }) => what !== "purr").map(({ at, what }) => `${at} ${what}`).join("\n")); process.exit(); }
await writeFile(join(work, "sounds.json"), JSON.stringify({ length: LENGTH, scenes, sounds }));
execFileSync(process.execPath, [join(import.meta.dirname, "sound.mjs"), join(work, "sounds.json"), join(work, "sound.wav")], { stdio: "inherit" });
const out = isQuick ? join(work, "quick.mp4") : join(site, "public/media/film.mp4");
execFileSync(ffmpeg, ["-y", "-loglevel", "error", "-framerate", String(FPS / every), "-i", join(work, "frames/%05d.jpg"), "-i", join(work, "sound.wav"),
  "-c:v", "libx264", "-preset", isQuick ? "fast" : "slow", "-crf", "21", "-tune", "animation", "-pix_fmt", "yuv420p", "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
  "-c:a", "aac", "-b:a", "160k", "-shortest", "-movflags", "+faststart", out], { stdio: "inherit" });
console.log(out);
if (!isQuick) {
  // What is there before it plays, and what other people see when somebody sends them the page.
  const meet = scenes.find(({ id }) => id === "meet"), still = join(frames, `${String(Math.round((meet.from + 2.9) * FPS)).padStart(5, "0")}.jpg`);
  execFileSync(ffmpeg, ["-y", "-loglevel", "error", "-i", still, "-vf", "scale=1600:-1", "-q:v", "4", join(site, "public/media/film.jpg")]);
  execFileSync(ffmpeg, ["-y", "-loglevel", "error", "-i", still, "-vf", "crop=1920:1008:0:72,scale=1200:630", "-q:v", "3", join(site, "public/media/share.jpg")]);
  await rm(frames, { recursive: true, force: true });
}
