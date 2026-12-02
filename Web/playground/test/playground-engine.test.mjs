// The real engine, as the page loads it (VX-1099; carried from the site with the
// page, VX-1140):  node --test Web/playground/test/
//
// Loads the module (Web/dist/ambient.wasm) through its loader
// (Web/dist/ambient-engine.js), the very files the page loads, as the page does
// but in Node, and runs every scene in Web/playground/playground.json: it paints
// (not one flat colour), it moves, it answers the pointer, the seasonal ones
// turn their year, and a step stays inside a frame's time. Skipped, saying so,
// while Web/dist holds no engine (Web/build.sh builds it).

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const DIST = join(ROOT, '../dist');
const LOADER = join(DIST, 'ambient-engine.js');
const WASM = join(DIST, 'ambient.wasm');
const data = JSON.parse(readFileSync(join(ROOT, 'playground.json'), 'utf8'));
const { seasonAt, seasonPress } = await import(new URL('../src/year.ts', import.meta.url).href);
const { fitScene } = await import(new URL('../src/fit.ts', import.meta.url).href);

const installed = existsSync(LOADER) && existsSync(WASM);
const opts = { skip: installed ? false : 'no engine — Web/dist holds none (Web/build.sh)', timeout: 300_000 };

/** A frame's time budget for one step at the page's size: 30 fps leaves 33 ms; a
 *  step must leave most of it to the browser. Generous on a busy machine. */
const STEP_BUDGET_MS = 12;

let engine;
async function load() {
  if (engine) return engine;
  const bytes = readFileSync(WASM);
  const { loadAmbient } = await import(pathToFileURL(LOADER).href);
  engine = await loadAmbient(bytes);
  engine.setClock(Date.UTC(2026, 10, 27, 20, 0) / 1000, -7 * 3600);
  return engine;
}

const digest = (frame) => createHash('sha1').update(frame).digest('hex');
function distinctColours(frame, limit = 4) {
  const seen = new Set();
  for (let i = 0; i < frame.length; i += 4 * 97) {
    seen.add((frame[i] << 16) | (frame[i + 1] << 8) | frame[i + 2]);
    if (seen.size >= limit) break;
  }
  return seen.size;
}

test('the engine knows every scene the playground plays, with its facts', opts, async () => {
  const e = await load();
  const names = e.scenes.map((s) => s.name);
  for (const s of data.scenes) assert.ok(names.includes(s), `the engine has "${s}"`);
  for (const s of e.scenes) {
    assert.equal(typeof s.title, 'string');
    assert.equal(typeof s.color, 'boolean');
    assert.equal(typeof s.seasonal, 'boolean');
    assert.equal(typeof s.drawsPointer, 'boolean');
  }
});

test('every scene paints, moves, takes the pointer, and steps inside a frame', opts, async (t) => {
  const e = await load();
  const rows = [];
  for (const scene of data.scenes) {
    // the laptop's size (1440 × 900 at 2×): 480 × 300 scene pixels
    const show = e.createShow({ scene, width: 480, height: 300, fps: data.fps });
    assert.equal(show.frame.length, 480 * 300 * 4, `${scene}: frame size`);
    show.step(1 / data.fps);
    const first = digest(show.frame);
    assert.ok(distinctColours(show.frame) >= 2, `${scene}: not one flat colour`);
    const times = [];
    for (let i = 0; i < data.fps * 3; i++) {
      if (i === 20) show.pointerMoved(240, 150);
      if (i === 25) show.pointerClicked(250, 160);
      const t0 = performance.now();
      show.step(1 / data.fps);
      times.push(performance.now() - t0);
    }
    show.pointerLeft();
    assert.notEqual(digest(show.frame), first, `${scene}: the picture moves`);
    times.sort((a, b) => a - b);
    const median = times[times.length >> 1];
    const worst = times[times.length - 1];
    rows.push(`${scene.padEnd(14)} median ${median.toFixed(2)} ms · worst ${worst.toFixed(2)} ms`);
    assert.ok(median < STEP_BUDGET_MS, `${scene}: median step ${median.toFixed(2)} ms`);
    show.destroy();
  }
  t.diagnostic('steps at 480×300 scene pixels:');
  for (const row of rows) t.diagnostic(row);
});

test('the seasonal scenes turn their year to the glyph pressed, and land reading as that season', opts, async () => {
  const e = await load();
  const seasonal = e.scenes.filter((s) => s.seasonal && data.scenes.includes(s.name));
  assert.ok(seasonal.length >= 5, 'tea garden, valley, city, high country, bonsai');
  for (const info of seasonal) {
    const show = e.createShow({ scene: info.name, width: 240, height: 156, fps: data.fps });
    show.step(1 / data.fps);
    const phase = show.yearPhase();
    assert.ok(phase !== null && phase >= 0 && phase <= 1, `${info.name}: a year`);
    // the page's own rule (year.ts), with the scene's points (SceneInfo.seasons, VX-1100)
    const want = (seasonAt(phase, info.seasons) + 2) % 4;
    const target = seasonPress(phase, want, info.seasons);
    assert.notEqual(target, null, `${info.name}: another season turns the year`);
    show.seekYear(target);
    assert.equal(show.seeking, true, `${info.name}: seeking`);
    for (let i = 0; i < data.fps * 30 && show.seeking; i++) show.step(1 / data.fps);
    assert.equal(show.seeking, false, `${info.name}: the seek lands`);
    const landed = show.yearPhase();
    assert.equal(seasonAt(landed, info.seasons), want, `${info.name}: reads as the season pressed (${target} → ${landed})`);
    assert.equal(seasonPress(landed, want, info.seasons), null, `${info.name}: and pressing it again does nothing`);
    show.destroy();
  }
  const still = e.createShow({ scene: 'reef', width: 240, height: 156, fps: data.fps });
  assert.equal(still.yearPhase(), null, 'a scene without a year has none');
  still.destroy();
});

test('go dissolves to another scene; shows come and go cleanly', opts, async () => {
  const e = await load();
  const before = e.liveShows ?? 0;
  const show = e.createShow({ scene: data.start, width: 240, height: 156, fps: data.fps });
  const preview = e.createShow({ scene: 'reef', width: 288, height: 187, fps: data.fps });
  show.go('bonsai');
  assert.equal(show.scene, 'bonsai');
  assert.equal(show.dissolving, true);
  for (let i = 0; i < data.fps * 5 && show.dissolving; i++) {
    show.step(1 / data.fps);
    preview.step(1 / data.fps);
  }
  assert.equal(show.dissolving, false, 'the dissolve lands');
  show.speed = 8;
  assert.equal(show.speed, 8);
  show.step(1 / data.fps);
  show.destroy();
  preview.destroy();
  if (e.liveShows !== undefined) assert.equal(e.liveShows, before, 'every show freed');
});

test('a short, wide window still gets a show the engine makes (the fit honours engine.minSide)', opts, async () => {
  const e = await load();
  assert.ok(Number.isInteger(e.minSide) && e.minSide > 0, `minSide ${e.minSide}`);
  for (const [w, h, dpr] of [[1280, 170, 1], [1440, 150, 2], [800, 100, 1], [1440, 900, 2], [390, 844, 3]]) {
    const f = fitScene({ boxWidth: w, boxHeight: h, devicePixelRatio: dpr, pixelPoints: data.pixelPoints, minSide: e.minSide });
    const show = e.createShow({ scene: data.start, width: f.width, height: f.height, fps: data.fps });
    show.step(1 / data.fps);
    assert.equal(show.frame.length, f.width * f.height * 4, `${w}×${h} @${dpr}×: ${f.width}×${f.height}`);
    show.destroy();
  }
});
