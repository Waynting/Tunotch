#!/usr/bin/env node
// Renders site/demo.html frame by frame into site/media/demo.mp4, demo.gif and
// poster.png. The page draws every frame from a time value, so the video is
// smooth no matter how slow the screenshots are.
//
// Needs ffmpeg and playwright-core with a Chromium. Without a global install:
//   npm i --prefix /tmp/tunotch-render playwright-core
//   npx --prefix /tmp/tunotch-render playwright-core install chromium-headless-shell
//   NODE_PATH=/tmp/tunotch-render/node_modules node scripts/render-demo.mjs
// CHROMIUM=/path/to/chrome uses a browser that is already installed.

import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import { mkdtempSync, rmSync, mkdirSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const require = createRequire(import.meta.url);
const { chromium } = require(require.resolve("playwright-core", { paths: (process.env.NODE_PATH || "").split(":").filter(Boolean).concat([process.cwd()]) }));

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const page = pathToFileURL(path.join(root, "site/demo.html")).href + "?render";
const out = path.join(root, "site/media");
const fps = Number(process.env.FPS || 30);

mkdirSync(out, { recursive: true });
const frames = mkdtempSync(path.join(tmpdir(), "tunotch-demo-"));

const browser = await chromium.launch(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {});
try {
  const tab = await browser.newPage({ viewport: { width: 640, height: 360 }, deviceScaleFactor: 2 });
  await tab.goto(page);
  await tab.evaluate(() => document.fonts.ready);
  const duration = await tab.evaluate(() => window.DURATION);
  const count = Math.round(duration * fps);
  for (let i = 0; i < count; i++) {
    await tab.evaluate((t) => window.render(t), i / fps);
    await tab.screenshot({ path: path.join(frames, `f${String(i).padStart(5, "0")}.png`) });
    if (i % fps === 0) process.stdout.write(`\rframe ${i}/${count}`);
  }
  // Poster: the expanded island with the pins.
  await tab.evaluate(() => window.render(11.8));
  await tab.screenshot({ path: path.join(out, "poster.png") });
  process.stdout.write("\n");
} finally {
  await browser.close();
}

const input = ["-y", "-loglevel", "error", "-framerate", String(fps), "-i", path.join(frames, "f%05d.png")];
execFileSync("ffmpeg", [...input, "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-preset", "slow",
  "-movflags", "+faststart", path.join(out, "demo.mp4")], { stdio: "inherit" });
execFileSync("ffmpeg", [...input, "-vf",
  "fps=15,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=160:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle",
  path.join(out, "demo.gif")], { stdio: "inherit" });
rmSync(frames, { recursive: true, force: true });
console.log(`Wrote ${path.relative(root, out)}/demo.mp4, demo.gif and poster.png`);
