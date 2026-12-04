// The playground's rules (VX-1099; carried from the site with the page, VX-1140):  node --test Web/playground/test/
//
// Her words (2026-11-27): "people should feel like they're on an art world that
// they can control", "it's very important that you keep it performant, add
// tests, try it out". The pieces here are the pure rules under the stage,
// /playground and the home row — Node strips their types itself, no dependency:
//   - the sizing rule: whole device pixels per scene pixel, a scene that covers
//     its box, the width bounds (src/scripts/playground/fit.ts);
//   - seasons and speeds as Ambient counts them (year.ts);
//   - the keys, and the play order's next and previous (keys.ts);
//   - when a frame steps (ticker.ts);
//   - the title's hard pixels and its leaving dissolve (title-pixels.ts);
//   - the data file and the link pills (config.ts, src/data/playground.json):
//     "make sure this piece is removeable" — `"links": []` leaves no markup.
// The built pages are scripts/playground-built.test.mjs; the real engine is
// scripts/playground-engine.test.mjs.
//
// In this repo (VX-1140): the page's sources are Web/playground/src/ (the site's
// src/scripts/playground/), its data Web/playground/playground.json (the site's
// src/data/playground.json, without the site home's two keys), the engine's
// catalog and thumbnails Web/dist (the site's copies of them), and these files
// Web/playground/test/ (the site's scripts/). Paths in the comments are the site's.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const mod = (p) => import(new URL(`../src/${p}`, import.meta.url).href);
const { fitScene, toScenePoint, coverScale, MIN_SCENE_WIDTH, MAX_SCENE_WIDTH } = await mod('fit.ts');
const { seasonOf, seasonTarget, seasonPress, seasonAt, seasonPoints, SEASON_LEAD, speedUp, speedDown, speedLabel, SPEED_STEPS } =
  await mod('year.ts');
const { keyAction, stepScene } = await mod('keys.ts');
const { Ticker } = await mod('ticker.ts');
const { pixelateTitle, titleRuns, titlePixel, titleWidthShare, titleNeedsRedraw, dissolveMoments, dissolveInto, INK_COLOR, DROP } =
  await mod('title-pixels.ts');
const { sceneTitle, defaultTitle, startScene, usableLinks, linksMarkup, engineSceneList } = await mod('config.ts');
const { titleStays, clockHour, clockStart } = await mod('address.ts');

const data = JSON.parse(readFileSync(join(ROOT, 'playground.json'), 'utf8'));
// the engine's own catalog: Web/dist/scenes.json, the engine this page loads
const ENGINE_SCENES = join(ROOT, '../dist/scenes.json');

// ---------------------------------------------------------------------------
// The sizing rule

const DPRS = [1, 1.25, 1.5, 2, 3];
const BOXES = {
  'laptop 1440×900': [1440, 900],
  'laptop 1728×1117': [1728, 1117],
  'big monitor 2560×1440': [2560, 1440],
  'huge monitor 3840×2160': [3840, 2160],
  'phone portrait 390×844': [390, 844],
  'phone portrait 375×667': [375, 667],
  'phone landscape 844×390': [844, 390],
  'home pond, laptop (457×296)': [457, 296],
  'home pond, tablet (684×443)': [684, 443],
  'home pond, phone (342×221)': [342, 221],
};

test('the sizing rule: whole device pixels, covers the box, overhangs by less than one scene pixel', () => {
  for (const [name, [w, h]] of Object.entries(BOXES)) {
    for (const dpr of DPRS) {
      const f = fitScene({ boxWidth: w, boxHeight: h, devicePixelRatio: dpr, pixelPoints: 3 });
      const at = `${name} @${dpr}×`;
      assert.ok(Number.isInteger(f.k) && f.k >= 1, `${at}: k = ${f.k}`);
      assert.ok(Number.isInteger(f.width) && Number.isInteger(f.height), `${at}: a whole scene`);
      // CSS size × dpr = scene × k exactly: whole device pixels per scene pixel
      assert.equal(Math.round(f.cssWidth * dpr * 1e6) / 1e6, f.width * f.k, `${at}: css width × dpr`);
      assert.equal(Math.round(f.cssHeight * dpr * 1e6) / 1e6, f.height * f.k, `${at}: css height × dpr`);
      const bw = Math.ceil(w * dpr - 1e-6);
      const bh = Math.ceil(h * dpr - 1e-6);
      assert.ok(f.width * f.k >= bw && f.height * f.k >= bh, `${at}: covers ${bw}×${bh} with ${f.width * f.k}×${f.height * f.k}`);
      assert.ok(f.width * f.k - bw < f.k && f.height * f.k - bh < f.k, `${at}: overhang under one scene pixel`);
    }
  }
});

test('the sizing rule: the scene stays between the width bounds wherever the box allows', () => {
  for (const [name, [w, h]] of Object.entries(BOXES)) {
    for (const dpr of DPRS) {
      const f = fitScene({ boxWidth: w, boxHeight: h, devicePixelRatio: dpr, pixelPoints: 3 });
      const bw = Math.ceil(w * dpr - 1e-6);
      const at = `${name} @${dpr}×: ${f.width}×${f.height}, k ${f.k}`;
      if (bw >= MIN_SCENE_WIDTH) assert.ok(f.width >= MIN_SCENE_WIDTH, `${at} is narrower than ${MIN_SCENE_WIDTH}`);
      else assert.equal(f.k, 1, `${at}: a box under the minimum gets k = 1`);
      assert.ok(f.width <= MAX_SCENE_WIDTH, `${at} is wider than ${MAX_SCENE_WIDTH}`);
    }
  }
});

test("the sizing rule: Ambient's 3 points a pixel where the box allows it", () => {
  // a 2× laptop: 6 device pixels a scene pixel; 1728×1117 is Ambient's own 576×373
  assert.deepEqual(
    pick(fitScene({ boxWidth: 1728, boxHeight: 1117, devicePixelRatio: 2, pixelPoints: 3 })),
    { k: 6, width: 576, height: 373 },
  );
  assert.deepEqual(pick(fitScene({ boxWidth: 1440, boxHeight: 900, devicePixelRatio: 2, pixelPoints: 3 })), { k: 6, width: 480, height: 300 });
  assert.deepEqual(pick(fitScene({ boxWidth: 1440, boxHeight: 900, devicePixelRatio: 1, pixelPoints: 3 })), { k: 3, width: 480, height: 300 });
  // a phone in portrait FILLS: the pixel gets smaller (4 device px, not 9) so the scene keeps its width
  const phone = fitScene({ boxWidth: 390, boxHeight: 844, devicePixelRatio: 3, pixelPoints: 3 });
  assert.deepEqual(pick(phone), { k: 4, width: 293, height: 633 });
  // a huge monitor: bigger pixels, never a wider scene than the bound
  const huge = fitScene({ boxWidth: 3840, boxHeight: 2160, devicePixelRatio: 1, pixelPoints: 3 });
  assert.ok(huge.k > 3 && huge.width <= MAX_SCENE_WIDTH, `${huge.k}, ${huge.width}`);
});

test("the sizing rule never asks the engine for a side under its minimum (a short, wide window)", () => {
  // the engine refuses a side under engine.minSide (64): a short box gets smaller pixels instead
  const ENGINE_MIN = 64;
  for (const [w, h, dpr] of [[1280, 170, 1], [1440, 150, 2], [800, 100, 1], [2560, 120, 2], [1440, 64, 1], [3840, 100, 1]]) {
    const f = fitScene({ boxWidth: w, boxHeight: h, devicePixelRatio: dpr, pixelPoints: 3, minSide: ENGINE_MIN });
    const at = `${w}×${h} @${dpr}×: ${f.width}×${f.height}, k ${f.k}`;
    assert.ok(f.height >= ENGINE_MIN && f.width >= ENGINE_MIN, at);
    assert.ok(f.width * f.k >= Math.ceil(w * dpr - 1e-6) && f.height * f.k >= Math.ceil(h * dpr - 1e-6), `${at}: covers the box`);
  }
  assert.deepEqual(pick(fitScene({ boxWidth: 1280, boxHeight: 170, devicePixelRatio: 1, pixelPoints: 3, minSide: ENGINE_MIN })), { k: 2, width: 640, height: 85 });
  // a box shorter than the minimum even at k = 1: the scene is the minimum, and the box hides the rest
  const tiny = fitScene({ boxWidth: 300, boxHeight: 40, devicePixelRatio: 1, pixelPoints: 3, minSide: ENGINE_MIN });
  assert.deepEqual(pick(tiny), { k: 1, width: 300, height: 64 });
  // where the box is tall enough the minimum changes nothing
  for (const [name, [w, h]] of Object.entries(BOXES)) {
    for (const dpr of DPRS) {
      const a = fitScene({ boxWidth: w, boxHeight: h, devicePixelRatio: dpr, pixelPoints: 3 });
      const b = fitScene({ boxWidth: w, boxHeight: h, devicePixelRatio: dpr, pixelPoints: 3, minSide: ENGINE_MIN });
      assert.deepEqual(pick(b), pick(a), `${name} @${dpr}×`);
    }
  }
});

test('the sizing rule survives nonsense input', () => {
  for (const bad of [0, -1, NaN, Infinity]) {
    const f = fitScene({ boxWidth: 400, boxHeight: 300, devicePixelRatio: bad, pixelPoints: 3 });
    assert.ok(f.k >= 1 && f.width >= 1 && f.height >= 1, `dpr ${bad}`);
    const g = fitScene({ boxWidth: bad, boxHeight: bad, devicePixelRatio: 2, pixelPoints: 3 });
    assert.ok(g.k >= 1 && g.width >= 1 && g.height >= 1, `box ${bad}`);
  }
});

const pick = ({ k, width, height }) => ({ k, width, height });

test('a canvas stretched to cover a grown box keeps its shape and covers it; one that covers stays (VX-1100)', () => {
  const fit = fitScene({ boxWidth: 1100, boxHeight: 700, devicePixelRatio: 1, pixelPoints: 3 });
  for (const [w, h] of [[1720, 430], [1720, 1100], [1100, 1400], [2560, 1440], [1101, 701]]) {
    const s = coverScale(fit, w, h);
    assert.ok(fit.cssWidth * s >= w - 1e-9 && fit.cssHeight * s >= h - 1e-9, `${w} × ${h}: ${s}`);
    assert.ok(Math.abs(fit.cssWidth * s - w) < 1e-9 || Math.abs(fit.cssHeight * s - h) < 1e-9, `${w} × ${h}: no more than it needs`);
  }
  for (const [w, h] of [[1100, 700], [900, 400], [10, 10]]) assert.equal(coverScale(fit, w, h), 1, `${w} × ${h}: already covered`);
  for (const bad of [NaN, Infinity, -5]) assert.equal(coverScale(fit, bad, bad), 1);
  assert.equal(coverScale({ cssWidth: 0, cssHeight: 0 }, 100, 100), 1);
});

test('a pointer maps to scene pixels, and outside the canvas to nothing', () => {
  const rect = { left: 100, top: 50, width: 480, height: 300 };
  assert.deepEqual(toScenePoint(100, 50, rect, 160, 100), { x: 0, y: 0 });
  assert.deepEqual(toScenePoint(340, 200, rect, 160, 100), { x: 80, y: 50 });
  assert.equal(toScenePoint(99, 60, rect, 160, 100), null);
  assert.equal(toScenePoint(580, 60, rect, 160, 100), null);
  assert.equal(toScenePoint(120, 60, { left: 0, top: 0, width: 0, height: 0 }, 160, 100), null);
});

// ---------------------------------------------------------------------------
// Seasons and speeds

test("seasons are Ambient's quarters from the first day of spring", () => {
  assert.equal(seasonOf(0), 0);
  assert.equal(seasonOf(0.249), 0);
  assert.equal(seasonOf(0.25), 1);
  assert.equal(seasonOf(0.5), 2);
  assert.equal(seasonOf(0.74), 2);
  assert.equal(seasonOf(0.75), 3);
  assert.equal(seasonOf(0.999), 3);
  assert.equal(seasonOf(1), 0, 'a whole year on is spring again');
  assert.equal(seasonOf(-0.1), 3, 'just before spring is winter');
});

test('a season glyph aims a little into its season, and lands in it', () => {
  for (let s = 0; s < 4; s++) {
    const p = seasonTarget(s);
    assert.equal(seasonOf(p), s, `season ${s}`);
    assert.ok(Math.abs(p - s / 4 - SEASON_LEAD) < 1e-9, `season ${s}: ${p}`);
    assert.ok(SEASON_LEAD < 0.25 / 2, 'well inside the season');
  }
  assert.equal(seasonTarget(4), seasonTarget(0));
});

test('a season glyph pressed, in a scene without its own points: the other quarters turn the year, the one showing does nothing', () => {
  for (let showing = 0; showing < 4; showing++) {
    for (const into of [0.001, SEASON_LEAD / 2, 0.2]) {
      const phase = showing / 4 + into;
      for (let pressed = 0; pressed < 4; pressed++) {
        const at = `showing ${showing} (phase ${phase}), pressed ${pressed}`;
        if (pressed === showing) assert.equal(seasonPress(phase, pressed), null, at);
        else assert.equal(seasonPress(phase, pressed), seasonTarget(pressed), at);
      }
    }
  }
  assert.equal(seasonPress(null, 2), null, 'a scene without a year');
  assert.equal(seasonPress(NaN, 2), null);
});

// Her words (2026-11-28): "sometimes it was not responding specifically to turning scenes to spring,
// and that wasn't working properly." Every glyph turned the year SEASON_LEAD into its quarter, 0.06 for
// spring, where the valley and the high country are still under snow; and from early in the spring
// quarter, spring was lit and pressing it did nothing (VX-1100, C5). The engine now names, per scene,
// where each season reads as itself (SceneInfo.seasons); these are the valley's and the high country's.
const VALLEY = [0.12, 0.3, 0.6, 0.8];
const HIGH_COUNTRY = [0.19, 0.3, 0.6, 0.85];

test("spring pressed early in the spring quarter, before the scene's spring point, turns the year there (C5)", () => {
  // phase 0.01: the spring quarter, but the valley is still under snow
  assert.equal(seasonPress(0.01, 0, VALLEY), 0.12, 'the valley: to its spring');
  assert.equal(seasonPress(0.01, 0, HIGH_COUNTRY), 0.19, 'the high country: to its spring');
  assert.equal(seasonPress(0.15, 0, HIGH_COUNTRY), 0.19, 'still before its spring');
  // and the year reads as winter there, so winter is the glyph lit, and pressing it does nothing
  assert.equal(seasonAt(0.01, VALLEY), 3);
  assert.equal(seasonPress(0.01, 3, VALLEY), null);
});

test("a season glyph turns the year to the scene's own point: the valley's and the high country's spring (C5)", () => {
  for (const from of [0.76, 0.9, 0.99]) {
    assert.equal(seasonPress(from, 0, VALLEY), 0.12, `the valley from winter (${from})`);
    assert.equal(seasonPress(from, 0, HIGH_COUNTRY), 0.19, `the high country from winter (${from})`);
  }
  assert.equal(seasonPress(0.65, 1, VALLEY), 0.3, 'summer from autumn: forward, round the year');
  assert.equal(seasonPress(0.2, 2, HIGH_COUNTRY), 0.6);
  assert.equal(seasonPress(0.2, 3, HIGH_COUNTRY), 0.85);
  assert.equal(seasonTarget(0, VALLEY), 0.12);
});

test("a press does nothing only when the year already reads as that season, at or past its point (C5)", () => {
  for (const [P, name] of [[VALLEY, 'valley'], [HIGH_COUNTRY, 'high country']]) {
    for (let s = 0; s < 4; s++) {
      const next = s < 3 ? P[s + 1] : P[0] + 1;
      for (const phase of [P[s], (P[s] + next) / 2, next - 0.001]) {
        const at = `${name}: season ${s} at ${phase}`;
        assert.equal(seasonAt(phase, P), s, at);
        assert.equal(seasonPress(phase, s, P), null, `${at}: pressing it does nothing`);
        for (let other = 0; other < 4; other++) {
          if (other !== s) assert.equal(seasonPress(phase, other, P), P[other], `${at}: pressing ${other} turns to its point`);
        }
      }
    }
  }
  // the season reads as itself past its quarter's end until the next point: late spring in the valley
  assert.equal(seasonAt(0.27, VALLEY), 0, 'spring until summer has arrived');
  assert.equal(seasonPress(0.27, 0, VALLEY), null, 'no year round for a picture that is spring already');
  assert.equal(seasonPress(0.27, 1, VALLEY), 0.3);
});

test("the points are read strictly: four increasing phases in 0 … 1, else the quarters (C5)", () => {
  assert.deepEqual(seasonPoints(VALLEY), VALLEY);
  for (const bad of [null, undefined, [], [0.1, 0.3, 0.6], [0.1, 0.3, 0.6, 0.8, 0.9], [0.3, 0.1, 0.6, 0.8], [0.1, 0.3, 0.6, 1], [0.1, NaN, 0.6, 0.8], ['0.1', 0.3, 0.6, 0.8]]) {
    assert.equal(seasonPoints(bad), null, JSON.stringify(bad));
    assert.equal(seasonPress(0.01, 0, bad), null, `${JSON.stringify(bad)}: the quarter rule (spring showing)`);
    assert.equal(seasonPress(0.9, 0, bad), seasonTarget(0), `${JSON.stringify(bad)}: the quarter rule's target`);
    assert.equal(seasonAt(0.01, bad), seasonOf(0.01));
  }
});

test(
  "the engine's catalog names points for every seasonal scene the page plays (C5)",
  {
    skip: !existsSync(ENGINE_SCENES)
      ? 'no engine — Web/dist/scenes.json (Web/build.sh)'
      : !JSON.parse(readFileSync(ENGINE_SCENES, 'utf8')).some((s) => s.seasons)
        ? 'the engine copied in names no points yet (an engine from before VX-1100)'
        : false,
  },
  () => {
    const catalog = engineSceneList(JSON.parse(readFileSync(ENGINE_SCENES, 'utf8')));
    for (const s of catalog.filter((s) => data.scenes.includes(s.name))) {
      if (!s.seasonal) continue;
      assert.ok(seasonPoints(s.seasons), `${s.name}: ${JSON.stringify(s.seasons)}`);
    }
    const spring = (n) => catalog.find((s) => s.name === n).seasons[0];
    assert.ok(spring('valley') >= 0.12, `the valley's spring ${spring('valley')}: out of the snow from 0.12`);
    assert.ok(spring('high-country') >= 0.19, `the high country's spring ${spring('high-country')}: out of the snow from 0.19`);
  },
);

test("the speed steps are Ambient's: ½ 1 2 4 8 16 32, staying at the ends", () => {
  assert.deepEqual([...SPEED_STEPS], [0.5, 1, 2, 4, 8, 16, 32]);
  assert.equal(speedUp(1), 2);
  assert.equal(speedUp(32), 32);
  assert.equal(speedDown(1), 0.5);
  assert.equal(speedDown(0.5), 0.5);
  assert.equal(speedUp(3), 4, 'between steps goes to the neighbour');
  assert.equal(speedDown(3), 2);
  assert.equal(speedLabel(0.5), '½×');
  assert.equal(speedLabel(8), '8×');
});

// ---------------------------------------------------------------------------
// Keys

test('the keys, as in Ambient', () => {
  const k = (key, more = {}) => keyAction({ key, ...more });
  assert.equal(k(' '), 'next');
  assert.equal(k('ArrowRight'), 'next');
  assert.equal(k('ArrowLeft'), 'previous');
  assert.equal(k('r'), 'restart');
  assert.equal(k('R'), 'restart');
  assert.equal(k('ArrowUp'), 'faster');
  assert.equal(k('ArrowDown'), 'slower');
  assert.equal(k('1'), 'normalSpeed');
  assert.equal(k('f'), 'fullscreen');
  assert.equal(k('g'), 'strip');
  assert.equal(k('Escape'), 'escape');
});

test('Tab is never bound, modified keys go to the browser, and only the speed keys repeat', () => {
  const k = (key, more = {}) => keyAction({ key, ...more });
  assert.equal(k('Tab'), null);
  assert.equal(k('r', { metaKey: true }), null, '⌘R reloads');
  assert.equal(k('ArrowLeft', { metaKey: true }), null, '⌘← goes back');
  assert.equal(k('ArrowLeft', { altKey: true }), null);
  assert.equal(k('f', { ctrlKey: true }), null);
  assert.equal(k(' ', { shiftKey: true }), null);
  assert.equal(k('x'), null);
  assert.equal(k('ArrowUp', { repeat: true }), 'faster');
  assert.equal(k('ArrowDown', { repeat: true }), 'slower');
  assert.equal(k(' ', { repeat: true }), null);
  assert.equal(k('Escape', { repeat: true }), null);
});

test('next and previous walk the play order and wrap', () => {
  const order = ['a', 'b', 'c'];
  assert.equal(stepScene(order, 'a', 1), 'b');
  assert.equal(stepScene(order, 'c', 1), 'a');
  assert.equal(stepScene(order, 'a', -1), 'c');
  assert.equal(stepScene(order, 'zzz', 1), 'a');
  assert.equal(stepScene(order, 'zzz', -1), 'c');
  assert.equal(stepScene([], 'a', 1), 'a');
});

// ---------------------------------------------------------------------------
// The frame clock

function stepsPerSecond(hz, fps, seconds = 4, jitter = 0) {
  const t = new Ticker(fps);
  let steps = 0;
  let total = 0;
  let now = 1000;
  t.reset(now);
  for (let i = 0; i < hz * seconds; i++) {
    now += 1000 / hz + (i % 2 ? jitter : -jitter);
    const dt = t.tick(now);
    if (dt !== null) {
      steps++;
      total += dt;
    }
  }
  return { rate: steps / seconds, total };
}

test('a 30 fps show steps 30 times a second on 60 and 120 Hz displays, near it on 144', () => {
  assert.equal(stepsPerSecond(60, 30).rate, 30);
  assert.equal(stepsPerSecond(60, 30, 4, 0.3).rate, 30, 'a frame landing a hair early still steps');
  assert.equal(stepsPerSecond(120, 30).rate, 30);
  const r144 = stepsPerSecond(144, 30).rate;
  assert.ok(r144 >= 28 && r144 <= 30, `144 Hz: ${r144}`);
});

test('the steps add up to real time, and a pause never becomes one long step', () => {
  const { total } = stepsPerSecond(60, 30, 4);
  assert.ok(Math.abs(total - 4) < 0.05, `stepped ${total}s of 4s`);
  const t = new Ticker(30);
  t.reset(0);
  t.tick(40);
  t.reset(60_000); // a minute hidden, then resumed
  assert.equal(t.tick(60_010), null);
  const dt = t.tick(60_034);
  assert.ok(dt !== null && dt < 0.05, `first step after the pause: ${dt}`);
});

// ---------------------------------------------------------------------------
// The title

test('the title: every word roman but the last, which is italic', () => {
  assert.deepEqual(titleRuns('planet lillian'), [
    { text: 'planet ', italic: false },
    { text: 'lillian', italic: true },
  ]);
  assert.deepEqual(titleRuns('  one  '), [{ text: 'one', italic: true }]);
  assert.deepEqual(titleRuns(''), []);
  assert.equal(titlePixel(6), 4, 'two thirds of a 6-device-pixel scene pixel');
  assert.equal(titlePixel(1), 1);
  assert.equal(titleWidthShare(1440), 0.5);
  assert.ok(titleWidthShare(390) > 0.8);
});

test('the title thresholds to hard pixels with a one-pixel drop', () => {
  // 3×3: one glyph pixel at (0,0) with alpha 200, a faint one at (2,0) with alpha 60
  const src = new Uint8ClampedArray(3 * 3 * 4);
  src[3] = 200;
  src[2 * 4 + 3] = 60;
  const out = pixelateTitle(src, 3, 3, INK_COLOR, 110);
  const px = (x, y) => [...out.slice((y * 3 + x) * 4, (y * 3 + x) * 4 + 4)];
  assert.deepEqual(px(0, 0), [...INK_COLOR, 255], 'ink');
  assert.deepEqual(px(1, 1), [...DROP], 'the drop, down and right');
  assert.deepEqual(px(2, 0), [0, 0, 0, 0], 'under the threshold: clear');
  for (const a of out.filter((_, i) => i % 4 === 3)) assert.ok(a === 0 || a === 255 || a === DROP[3], 'only hard pixels');
});

test('once the show starts, the title is drawn again when its scene pixel or its ink changed (G3)', () => {
  // a short window, 1440 × 150 @2: before the show the title is drawn at the fit without the engine's
  // floor (k 6, a title pixel of 4); the show's fit, with the floor of 64, is k 4 (a title pixel of 3)
  const before = fitScene({ boxWidth: 1440, boxHeight: 150, devicePixelRatio: 2, pixelPoints: 3 }).k;
  const live = fitScene({ boxWidth: 1440, boxHeight: 150, devicePixelRatio: 2, pixelPoints: 3, minSide: 64 }).k;
  assert.deepEqual([before, live], [6, 4]);
  assert.notEqual(titlePixel(before), titlePixel(live));
  assert.equal(titleNeedsRedraw({ k: before, mono: false }, { k: live, mono: false }), true, 'a new scene pixel');
  assert.equal(titleNeedsRedraw({ k: 6, mono: false }, { k: 6, mono: true }), true, 'a new ink');
  assert.equal(titleNeedsRedraw({ k: 6, mono: true }, { k: 4, mono: false }), true, 'both');
  assert.equal(titleNeedsRedraw({ k: 6, mono: false }, { k: 6, mono: false }), false, 'nothing changed');
  assert.equal(titleNeedsRedraw(null, { k: 4, mono: true }), false, "not drawn yet: its fonts' promise draws it");
});

// VX-1100, note 6 — her words: "when title is on, the city should ensure that the billboard isn't
// underneath the title"; on who moves, "agreed the billboard should move, not the title". The page tells
// each show the box the title may occupy, from the sizing rule alone (no font: right from the first frame,
// before the faces have loaded), and the city builds its billboard clear of it. The title as drawn must
// always lie inside that box.
test('the drawn title always lies inside the box the show keeps clear (titleBounds: the sizing rule, no font)', async () => {
  const { titlePlacement, titleBounds } = await mod('title-pixels.ts');
  // type of every plausible shape: wide and narrow faces, short and long descenders, a face that does not
  // scale quite linearly with its size
  const faces = [];
  for (const a of [2.6, 4.4, 5.2, 7.5]) for (const c of [0.18, 0.32]) {
    faces.push((px) => ({ width: a * px * (1 + 0.012 * Math.sin(px * 1.7)), ascent: 0.78 * px, descent: c * px }));
  }
  let checked = 0;
  for (const vw of [360, 375, 390, 430, 480, 600, 768, 1024, 1280, 1440, 1728, 2560]) {
    for (const vh of [360, 600, 667, 800, 844, 900, 1117, 1440]) {
      for (const dpr of [1, 1.25, 2, 3]) {
        const { k } = fitScene({ boxWidth: vw, boxHeight: vh, devicePixelRatio: dpr, pixelPoints: data.pixelPoints, minSide: 64 });
        for (const widthShare of [undefined, 0.62]) {
          const l = { k, devicePixelRatio: dpr, viewportWidth: vw, viewportHeight: vh, widthShare };
          const b = titleBounds(l);
          for (const measure of faces) {
            const p = titlePlacement(measure, l);
            if (p.px <= 8) continue; // the type's floor (a title too long for its box): not this title, not these boxes
            const where = `${vw} × ${vh} @${dpr} k ${k} share ${widthShare ?? 'rule'}: title ${JSON.stringify(p)} bounds ${JSON.stringify(b)}`;
            assert.ok(p.left >= b.left - 1e-9 && p.top >= b.top - 1e-9, where);
            assert.ok(p.left + p.cssWidth <= b.left + b.width + 1e-9 && p.top + p.cssHeight <= b.top + b.height + 1e-9, where);
            checked++;
          }
        }
      }
    }
  }
  assert.ok(checked > 5000, `${checked} titles checked`);
});

test("the title's box: centred across, its middle 0.42 down, half a laptop's width, in the show's own pixels", async () => {
  const { titleBounds, cssBoxToScene } = await mod('title-pixels.ts');
  // a 1440 × 900 laptop at 2×: the show is 480 × 300 at k = 6 (3 CSS px a scene pixel)
  const b = titleBounds({ k: 6, devicePixelRatio: 2, viewportWidth: 1440, viewportHeight: 900 });
  assert.ok(Math.abs(b.left + b.width / 2 - 720) < 1e-9, 'centred across');
  assert.ok(Math.abs(b.top + b.height / 2 - 0.42 * 900) < 1e-9, 'its middle 0.42 down');
  // its slack (7 %), the canvas's pad and drop (6 title pixels, 4 device pixels each: 12 CSS px), a device pixel each side
  assert.ok(b.width > 720 && b.width <= 720 * 1.07 + 18, `about half the width, with its slack: ${b.width}`);
  assert.ok(b.height > 180 && b.height <= 180 * 1.07 + 18, `at most a fifth of the height, with its slack: ${b.height}`);
  const s = cssBoxToScene(b, 6, 2);
  assert.deepEqual(Object.keys(s), ['x', 'y', 'width', 'height']);
  assert.ok(Math.abs(s.x - b.left / 3) < 1e-9 && Math.abs(s.width - b.width / 3) < 1e-9, 'scene pixels: CSS × dpr / k');
  // a phone: 84 % of the width
  const phone = titleBounds({ k: 4, devicePixelRatio: 3, viewportWidth: 390, viewportHeight: 844 });
  assert.ok(phone.width > 0.84 * 390 && phone.width < 390, `${phone.width}`);
});

// VX-1100, ladder round 1, F4: the data's `subtitle` is hers to fill without code (empty today), and the page
// sets its line under the title (src/pages/playground.astro: `.pg-subtitle` at the drawn title's bottom plus
// 0.6rem, 0.78rem type at 1.4 line height, centred across). When there is one, the box the show keeps clear
// reaches down over that line; when there is none, the box is the one it always was.
test("the title's box reaches down over a subtitle's line when there is one; without one it is today's box (F4)", async () => {
  const { titlePlacement, titleBounds, SUBTITLE_FALLBACK_TOP } = await mod('title-pixels.ts');
  // without a subtitle: the boxes the code before F4 gave, to the last digit (and nonsense reads as none)
  const before = [
    [{ k: 6, devicePixelRatio: 2, viewportWidth: 1440, viewportHeight: 900 }, { left: 327.5, top: 274.5, width: 785, height: 207 }],
    [{ k: 4, devicePixelRatio: 3, viewportWidth: 390, viewportHeight: 844 },
      { left: 16.166666666666668, top: 260.64666666666665, width: 357.6666666666667, height: 187.66666666666666 }],
    [{ k: 9, devicePixelRatio: 3, viewportWidth: 844, viewportHeight: 390 },
      { left: 143.66666666666666, top: 115.46666666666665, width: 556.6666666666666, height: 96.66666666666667 }],
    [{ k: 6, devicePixelRatio: 2, viewportWidth: 1024, viewportHeight: 500 }, { left: 231.5, top: 149.5, width: 561, height: 121 }],
    [{ k: 3, devicePixelRatio: 1, viewportWidth: 1280, viewportHeight: 800 }, { left: 290, top: 243, width: 700, height: 186 }],
    [{ k: 5, devicePixelRatio: 2, viewportWidth: 600, viewportHeight: 430 }, { left: 49.75, top: 129.85, width: 500.5, height: 101.5 }],
    [{ k: 3, devicePixelRatio: 1, viewportWidth: 720, viewportHeight: 450 }, { left: 89, top: 133, width: 542, height: 112 }],
    [{ k: 2, devicePixelRatio: 1, viewportWidth: 640, viewportHeight: 360, widthShare: 0.62 },
      { left: 103.5, top: 108.19999999999999, width: 433, height: 86 }],
  ];
  for (const [l, box] of before) {
    assert.deepEqual(titleBounds(l), box, JSON.stringify(l));
    assert.deepEqual(titleBounds(l, null), box);
    assert.deepEqual(titleBounds(l, { gap: 9.6, height: 0, width: 300 }), box, 'a line of no height is none');
    assert.deepEqual(titleBounds(l, { gap: NaN, height: NaN, width: NaN }), box, 'nonsense is none');
  }
  // with one (a fixture: the page's own metrics, 16 px to the rem): wherever the page puts the line — under
  // the title as drawn, or at its fallback place before the title is drawn — it lies inside the box, and the
  // box still holds the title's own
  const faces = [];
  for (const a of [2.6, 5.2, 7.5]) for (const c of [0.18, 0.32]) faces.push((px) => ({ width: a * px, ascent: 0.78 * px, descent: c * px }));
  let checked = 0;
  for (const vw of [360, 390, 430, 600, 844, 1024, 1440, 2560]) {
    for (const vh of [360, 390, 500, 667, 844, 900, 1440]) {
      for (const dpr of [1, 2, 3]) {
        const { k } = fitScene({ boxWidth: vw, boxHeight: vh, devicePixelRatio: dpr, pixelPoints: data.pixelPoints, minSide: 64 });
        const l = { k, devicePixelRatio: dpr, viewportWidth: vw, viewportHeight: vh };
        const own = titleBounds(l);
        for (const width of [40, 330, 4000]) {
          const sub = { gap: 0.6 * 16, height: 0.78 * 16 * 1.4, width };
          const b = titleBounds(l, sub);
          const where = `${vw} × ${vh} @${dpr}, a line ${width} wide: ${JSON.stringify(b)}`;
          assert.ok(b.left <= own.left + 1e-9 && b.top === own.top && b.left + b.width >= own.left + own.width - 1e-9
            && b.top + b.height >= own.top + own.height, `${where}: holds the title's own box`);
          const lineW = Math.min(width, vw);
          const inside = (top) => top >= b.top - 1e-9 && top + sub.height <= b.top + b.height + 1e-9
            && (vw - lineW) / 2 >= b.left - 1e-9 && (vw + lineW) / 2 <= b.left + b.width + 1e-9;
          assert.ok(inside(SUBTITLE_FALLBACK_TOP * vh + sub.gap), `${where}: the line at its fallback place`);
          for (const measure of faces) {
            const p = titlePlacement(measure, l);
            if (p.px <= 8) continue;
            assert.ok(inside(p.top + p.cssHeight + sub.gap), `${where}: the line under the title as drawn ${JSON.stringify(p)}`);
            checked++;
          }
        }
      }
    }
  }
  assert.ok(checked > 1000, `${checked} lines checked`);
  // and the box reaches no further than the line: its bottom is the title's box's, the gap and the line
  const l = { k: 6, devicePixelRatio: 2, viewportWidth: 1440, viewportHeight: 900 };
  const b = titleBounds(l, { gap: 9.6, height: 17.472, width: 300 });
  assert.ok(Math.abs(b.top + b.height - (274.5 + 207 + 9.6 + 17.472)) < 1e-9 && b.left === 327.5 && b.width === 785, JSON.stringify(b));
});

// VX-1100, ladder round 3, H1 with H2 and H4 (R-RV-6, which replaces R-RV-5): the show is fitted to the stage's own
// box (`.pg-stage`, the largest viewport, 100lvh), which a phone's browser bar does not change, and is not remade
// when the bar comes or goes. The title was placed on the window's present height (innerHeight), which the bar does
// change: so the title moved over a scene that did not, and some order of events always left the box the show was
// made with somewhere the title was not (round 3's H1: built with the bar hidden, then the bar shows). Now the title
// is laid out on the stage's own box, the same box the show is fitted to: one measure for both
// (./title-pixels.ts stageTitleBox), and the box each show keeps clear is the title's box on it (stageKeepClear),
// the one composition page.ts calls (H2: no test holds its own copy of it).
const stageCases = () => {
  // phones held sideways and upright (the review's, and round 2's), each with no bar and with a bar of 20, 44, 56
  // (Chrome on Android's toolbar) and 100 CSS px (a tall bar): the window's height is the stage's less the bar
  const out = [];
  for (const [vw, vh, dpr] of [[844, 390, 3], [800, 360, 3], [740, 360, 3], [667, 375, 2], [932, 430, 3], [852, 393, 3],
    [390, 844, 3], [375, 667, 2], [360, 800, 3]]) {
    for (const bar of [0, 20, 44, 56, 100]) out.push([vw, vh, dpr, bar]);
  }
  return out;
};
const faces = [];
for (const a of [2.6, 4.4, 5.2, 7.5]) for (const c of [0.18, 0.32]) {
  faces.push((px) => ({ width: a * px * (1 + 0.012 * Math.sin(px * 1.7)), ascent: 0.78 * px, descent: c * px }));
}
const containsScene = (b, a) => a.x >= b.x - 1e-9 && a.y >= b.y - 1e-9 && a.x + a.width <= b.x + b.width + 1e-9 && a.y + a.height <= b.y + b.height + 1e-9;

test("/playground lays its title out on the stage's own box, whatever the window's height: the title and the box a show keeps clear do not move with a browser's bar (R-RV-6)", async () => {
  const { titlePlacement, titleBounds, stageTitleBox, stageKeepClear, cssBoxToScene, SUBTITLE_FALLBACK_TOP } = await mod('title-pixels.ts');
  const sub = { gap: 0.6 * 16, height: 0.78 * 16 * 1.4, width: 330 };
  const saved = globalThis.window;
  let titles = 0;
  try {
    for (const [vw, vh, dpr, bar] of stageCases()) {
      // a window the stage's width and the stage's height less the bar: what a page reading the window would see
      globalThis.window = { innerWidth: vw, innerHeight: vh - bar, devicePixelRatio: dpr };
      const stage = { width: vw, height: vh, devicePixelRatio: dpr };
      const { k } = fitScene({ boxWidth: vw, boxHeight: vh, devicePixelRatio: dpr, pixelPoints: data.pixelPoints, minSide: 64 });
      const where = `${vw} × ${vh} @${dpr}, a bar of ${bar} (the window ${vh - bar} tall)`;
      const l = stageTitleBox(stage, k);
      assert.deepEqual(l, { k, devicePixelRatio: dpr, viewportWidth: vw, viewportHeight: vh }, `${where}: laid out on the stage's box`);
      for (const s of [null, sub]) {
        const kept = stageKeepClear(stage, k, s);
        // the same box with no bar at all: the window's height does not enter
        globalThis.window = { innerWidth: vw, innerHeight: vh, devicePixelRatio: dpr };
        assert.deepEqual(stageKeepClear(stage, k, s), kept, `${where}${s ? ', a subtitle' : ''}: the box does not depend on the window's height`);
        assert.deepEqual(stageTitleBox(stage, k), l, `${where}: nor does the title's layout`);
        globalThis.window = { innerWidth: vw, innerHeight: vh - bar, devicePixelRatio: dpr };
        // the box is the title's box on the stage, in the show's scene pixels
        assert.deepEqual(kept, cssBoxToScene(titleBounds(l, s), k, dpr), `${where}: the title's box on the stage's box`);
        // the title as drawn lies inside it, on every face
        for (const measure of faces) {
          const p = titlePlacement(measure, l);
          if (p.px <= 8) continue;
          const drawn = cssBoxToScene({ left: p.left, top: p.top, width: p.cssWidth, height: p.cssHeight }, k, dpr);
          assert.ok(containsScene(kept, drawn), `${where}: the title drawn ${JSON.stringify(p)} inside ${JSON.stringify(kept)}`);
          // and a subtitle's line, under the title as drawn and at its fallback place (52 % of the stage's height:
          // its containing block, the box the title is laid out on — round 1's R-RV-3 closes here)
          if (s) {
            const line = (top) => cssBoxToScene({ left: (vw - Math.min(s.width, vw)) / 2, top, width: Math.min(s.width, vw), height: s.height }, k, dpr);
            assert.ok(containsScene(kept, line(p.top + p.cssHeight + s.gap)), `${where}: the subtitle under the drawn title`);
            assert.ok(containsScene(kept, line(SUBTITLE_FALLBACK_TOP * vh + s.gap)), `${where}: the subtitle at its fallback place`);
          }
          titles++;
        }
      }
    }
  } finally {
    if (saved === undefined) delete globalThis.window;
    else globalThis.window = saved;
  }
  assert.ok(titles > 500, `${titles} titles checked`);
});

// "A laptop's browser must not change at all": there the stage's box is the window's (the same whole numbers, at the
// browser's own zoom), so the title's layout and its box are what the code before R-RV-6 gave, to the last digit.
// The placements below were printed by that code (page.ts's composition then: the window's width and height, the
// span of two equal heights) with one fixed type measure; the boxes are round 1's F4 eight (the show's scene pixels
// for the seven /playground windows, and home's own with its width share, whose code is unchanged).
test("in a laptop's browser the title and its box are where they always were, to the last digit (R-RV-6)", async () => {
  const { titlePlacement, titleBounds, stageTitleBox, stageKeepClear, cssBoxToScene } = await mod('title-pixels.ts');
  const face = (px) => ({ width: 5.2 * px, ascent: 0.78 * px, descent: 0.25 * px });
  const before = [
    [[1440, 900, 2], 6, { left: 356, top: 301, cssWidth: 728, cssHeight: 154, px: 69, w: 364, h: 77, tp: 4 }, { x: 109.16666666666666, y: 91.5, width: 261.66666666666663, height: 69 }],
    [[1181, 774, 2], 6, { left: 288.5, top: 261, cssWidth: 604, cssHeight: 128, px: 57, w: 302, h: 64, tp: 4 }, { x: 89.33333333333333, y: 78.52666666666666, width: 215, height: 59.666666666666664 }],
    [[1728, 1117, 2], 6, { left: 427, top: 378, cssWidth: 874, cssHeight: 182, px: 83, w: 437, h: 91, tp: 4 }, { x: 131.5, y: 114.21333333333332, width: 313, height: 84.33333333333333 }],
    [[1280, 800, 1], 3, { left: 312, top: 267, cssWidth: 656, cssHeight: 138, px: 62, w: 328, h: 69, tp: 2 }, { x: 96.66666666666666, y: 81, width: 233.33333333333331, height: 62 }],
    [[1024, 500, 2], 6, { left: 252, top: 154, cssWidth: 520, cssHeight: 112, px: 49, w: 260, h: 56, tp: 4 }, { x: 77.16666666666666, y: 49.83333333333333, width: 187, height: 40.33333333333333 }],
    [[2560, 1440, 2], 6, { left: 635, top: 473, cssWidth: 1290, cssHeight: 264, px: 123, w: 645, h: 132, tp: 4 }, { x: 196.16666666666666, y: 147.76666666666665, width: 461, height: 107.66666666666666 }],
    [[1366, 768, 1], 3, { left: 334, top: 250, cssWidth: 698, cssHeight: 146, px: 66, w: 349, h: 73, tp: 2 }, { x: 103.33333333333333, y: 77.52, width: 248.66666666666666, height: 60 }],
  ];
  for (const [[vw, vh, dpr], k, placement, box] of before) {
    const where = `${vw} × ${vh} @${dpr}`;
    const { k: fk } = fitScene({ boxWidth: vw, boxHeight: vh, devicePixelRatio: dpr, pixelPoints: data.pixelPoints, minSide: 64 });
    assert.equal(fk, k, `${where}: the show's scene pixel`);
    const p = titlePlacement(face, stageTitleBox({ width: vw, height: vh, devicePixelRatio: dpr }, k));
    assert.deepEqual({ left: p.left, top: p.top, cssWidth: p.cssWidth, cssHeight: p.cssHeight, px: p.px, w: p.w, h: p.h, tp: p.tp }, placement, `${where}: the title where it was`);
    assert.deepEqual(stageKeepClear({ width: vw, height: vh, devicePixelRatio: dpr }, k), box, `${where}: the box where it was`);
  }
  // round 1's F4 boxes, CSS px (the code before F4 printed them), through the stage's box
  const f4 = [
    [{ k: 6, devicePixelRatio: 2, viewportWidth: 1440, viewportHeight: 900 }, { left: 327.5, top: 274.5, width: 785, height: 207 }],
    [{ k: 4, devicePixelRatio: 3, viewportWidth: 390, viewportHeight: 844 },
      { left: 16.166666666666668, top: 260.64666666666665, width: 357.6666666666667, height: 187.66666666666666 }],
    [{ k: 9, devicePixelRatio: 3, viewportWidth: 844, viewportHeight: 390 },
      { left: 143.66666666666666, top: 115.46666666666665, width: 556.6666666666666, height: 96.66666666666667 }],
    [{ k: 6, devicePixelRatio: 2, viewportWidth: 1024, viewportHeight: 500 }, { left: 231.5, top: 149.5, width: 561, height: 121 }],
    [{ k: 3, devicePixelRatio: 1, viewportWidth: 1280, viewportHeight: 800 }, { left: 290, top: 243, width: 700, height: 186 }],
    [{ k: 5, devicePixelRatio: 2, viewportWidth: 600, viewportHeight: 430 }, { left: 49.75, top: 129.85, width: 500.5, height: 101.5 }],
    [{ k: 3, devicePixelRatio: 1, viewportWidth: 720, viewportHeight: 450 }, { left: 89, top: 133, width: 542, height: 112 }],
  ];
  for (const [l, box] of f4) {
    const stage = { width: l.viewportWidth, height: l.viewportHeight, devicePixelRatio: l.devicePixelRatio };
    assert.deepEqual(titleBounds(stageTitleBox(stage, l.k)), box, JSON.stringify(l));
    assert.deepEqual(stageKeepClear(stage, l.k), cssBoxToScene(box, l.k, l.devicePixelRatio), JSON.stringify(l));
    assert.deepEqual(stageKeepClear(stage, l.k, null), stageKeepClear(stage, l.k));
  }
  // home's (its own width share, its own window; home.ts is unchanged)
  assert.deepEqual(titleBounds({ k: 2, devicePixelRatio: 1, viewportWidth: 640, viewportHeight: 360, widthShare: 0.62 }),
    { left: 103.5, top: 108.19999999999999, width: 433, height: 86 });
});

// H2, and ladder round 4, J2: the title's code on the page is ./stage-title.ts, over the exported pair above (run in
// the fake DOM by scripts/playground-stage.test.mjs, the window's sizes moving under a stage held still); page.ts calls
// it and has no composition of its own. A belt over that run: neither file reads a size of the window's (its inner
// size, its visual viewport, the client size, the screen). page.ts's one `documentElement` is the fullscreen key's
// (`requestFullscreen`), not the title's: that word is forbidden in the title's module alone.
test("page.ts lays the title out through ./stage-title.ts only, and neither reads a size of the window's (R-RV-6, H2, J2)", () => {
  const code = (f) => readFileSync(join(ROOT, 'src', f), 'utf8').replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, ''); // the code, not its comments
  const page = code('page.ts');
  const title = code('stage-title.ts');
  for (const [name, c] of [['page.ts', page], ['stage-title.ts', title]]) {
    assert.doesNotMatch(c, /\binner(Width|Height)\b|\bvisualViewport\b|\bclient(Width|Height)\b|\bscreen\s*\??\./, `${name}: no size of the window's`);
  }
  assert.doesNotMatch(title, /\bdocumentElement\b/, "stage-title.ts: nor the document element's");
  assert.doesNotMatch(page, /\btitle\w*Bounds\b|\bcssBoxToScene\b|\bstageKeepClear\b|\bstageTitleBox\b|\bfitScene\b/, 'page.ts: no composition of its own');
  assert.match(page, /\bstageTitle\(\{\s*host:\s*root,/, "page.ts: the module, on the stage's element");
  assert.match(page, /title\.draw\(onStage\.layout\(/, "page.ts: the title drawn on the module's layout");
  assert.match(page, /keepClear:\s*onStage\.keepClear,/, "page.ts: each show's box, the module's");
  assert.match(title, /stageKeepClear\(/, 'stage-title.ts: the box each show keeps clear');
  assert.match(title, /stageTitleBox\(/, 'stage-title.ts: the title laid out on the same box');
  assert.match(title, /\bo\.host\.getBoundingClientRect\(\)/, "stage-title.ts: the stage's own box, read off its element");
  // ladder round 4, J1: at the stage's word the title is drawn again and the show handed its box again
  assert.match(page, /onRefit:\s*\(\)\s*=>\s*\{\s*drawTitle\(\);\s*stage\?\.refreshKeepClear\(\);\s*\}/, 'onRefit: the title drawn, the show told');
});

// The title is drawn again when the box it is laid out on (the stage's) or the pixel ratio changes, and never for
// the window alone. The two boxes compared are two reads of the one element, never a whole number against a
// fractional one (round 3's H4). Home's form, with no box, is as before.
test("the title is drawn again when the stage's box or the pixel ratio changes, never for the window alone (R-RV-6)", () => {
  const on = (width, height, devicePixelRatio = 3) => ({ width, height, devicePixelRatio });
  const drawn = { k: 9, mono: false, on: on(844, 390) };
  assert.equal(titleNeedsRedraw(drawn, { k: 9, mono: false, on: on(844, 390) }), false, 'the same box: nothing (a bar came or went)');
  assert.equal(titleNeedsRedraw(drawn, { k: 9, mono: false, on: on(844, 389.5) }), true, "the stage's box a half pixel shorter");
  assert.equal(titleNeedsRedraw(drawn, { k: 9, mono: false, on: on(390, 844) }), true, 'turned');
  assert.equal(titleNeedsRedraw(drawn, { k: 9, mono: false, on: on(844, 390, 2) }), true, 'a new pixel ratio');
  assert.equal(titleNeedsRedraw(drawn, { k: 6, mono: false, on: on(844, 390) }), true, 'a new scene pixel');
  assert.equal(titleNeedsRedraw(drawn, { k: 9, mono: true, on: on(844, 390) }), true, 'a new ink');
  assert.equal(titleNeedsRedraw(null, { k: 9, mono: false, on: on(844, 390) }), false, "not drawn yet: its fonts' promise draws it");
  assert.equal(titleNeedsRedraw({ k: 9, mono: false }, { k: 9, mono: false, on: on(844, 390) }), true, 'drawn on no known box');
  assert.equal(titleNeedsRedraw({ k: 6, mono: false }, { k: 6, mono: false }), false, "home's form: as before");
});

// What is left, and how far: the stage remakes the show only when its fit changes. A stage box that changes by less
// than a scene pixel (a fraction of a zoom, a browser that moves 100lvh a hair) keeps the show and the box it was
// made with, while the title is laid out on the box as it now is. Every box with the same fit, by an eighth of a
// device pixel each way, at the phones and laptops below: the title's box stands at most two thirds of a scene pixel
// outside the box the show was made with — inside the city's own margin of 4 scene pixels round it.
test("a stage box that moves less than a scene pixel keeps the show; the title's box then stays inside the city's margin round the box it was made with (R-RV-6)", async () => {
  const { stageKeepClear } = await mod('title-pixels.ts');
  const fit = (w, h, dpr) => fitScene({ boxWidth: w, boxHeight: h, devicePixelRatio: dpr, pixelPoints: data.pixelPoints, minSide: 64 });
  const same = (a, b) => a.k === b.k && a.width === b.width && a.height === b.height;
  const outside = (a, b) => Math.max(0, b.x - a.x, a.x + a.width - (b.x + b.width), b.y - a.y, a.y + a.height - (b.y + b.height));
  let worst = 0, boxes = 0;
  for (const [W, H, dpr] of [[844, 390, 3], [800, 360, 3], [667, 375, 2], [390, 844, 3], [375, 667, 2], [1440, 900, 2],
    [1181, 774, 2], [1024, 500, 2], [1280, 300, 2], [720, 192, 1]]) {
    const f0 = fit(W, H, dpr);
    const made = stageKeepClear({ width: W, height: H, devicePixelRatio: dpr }, f0.k);
    const step = 1 / (8 * dpr), reach = f0.k / dpr;
    for (let dw = -reach; dw <= reach; dw += step) for (let dh = -reach; dh <= reach; dh += step) {
      if (!same(fit(W + dw, H + dh, dpr), f0)) continue;
      const o = outside(stageKeepClear({ width: W + dw, height: H + dh, devicePixelRatio: dpr }, f0.k), made);
      if (o > worst) worst = o;
      boxes++;
    }
  }
  assert.ok(boxes > 10000, `${boxes} boxes`);
  assert.ok(worst <= 2 / 3 + 1e-9, `at most ${worst} scene px outside`);
});

test("the title's leaving dissolve: nothing gone at 0, everything at 1, in a fixed random order", () => {
  const base = new Uint8ClampedArray(50 * 4).fill(255);
  const m = dissolveMoments(50, 7);
  assert.deepEqual(dissolveMoments(50, 7), m, 'seeded');
  const out = new Uint8ClampedArray(base.length);
  const alive = (p) => dissolveInto(base, m, p, out).filter((_, i) => i % 4 === 3 && _ > 0).length;
  assert.equal(alive(0), 50);
  assert.equal(alive(1.0001), 0);
  const half = alive(0.5);
  assert.ok(half > 10 && half < 40, `half way: ${half} of 50 left`);
});

// ---------------------------------------------------------------------------
// The data file and the links

test('titles: the data overrides, else the engine, else Ambient’s rule', () => {
  assert.equal(defaultTitle('koi-ripple'), 'Koi ripple');
  const engine = [{ name: 'starlings', title: 'Starlings at dusk' }];
  assert.equal(sceneTitle('starlings', {}, engine), 'Starlings at dusk');
  assert.equal(sceneTitle('starlings', { titles: { starlings: 'Birds' } }, engine), 'Birds');
  assert.equal(sceneTitle('sand-garden', {}, engine), 'Sand garden');
  assert.deepEqual(engineSceneList({ scenes: engine }), engine);
  assert.deepEqual(engineSceneList(engine), engine);
  assert.equal(engineSceneList(null), null);
});

test('the start scene: a #scene that names one, else `start`', () => {
  const d = { scenes: ['a', 'b'], start: 'b' };
  assert.equal(startScene('#a', d), 'a');
  assert.equal(startScene('', d), 'b');
  assert.equal(startScene('#nope', d), 'b');
  assert.equal(startScene('#b', { scenes: ['a', 'b'], start: 'gone' }), 'b');
  assert.equal(startScene('', { scenes: ['a', 'b'], start: 'gone' }), 'a');
});

test('the start scene: a malformed # never throws, it opens on `start`', () => {
  const d = { scenes: ['a', 'b'], start: 'b' };
  assert.equal(startScene('#%', d), 'b');
  assert.equal(startScene('#%E0%A4%A', d), 'b');
  assert.equal(startScene('#a%', d), 'b');
  assert.equal(startScene('#%61', d), 'a', 'a well-formed escape still decodes');
});

// Her words (2026-11-27): "I want the ability to make the words Planet Lillian
// stay (this is mostly for taking videos). perhaps a different URL would be the
// best solution?"
test('the title stays when the address says ?title, and only then', () => {
  assert.equal(titleStays('?title'), true);
  assert.equal(titleStays('?title=stay'), true);
  assert.equal(titleStays('?a=1&title'), true);
  assert.equal(titleStays(''), false);
  assert.equal(titleStays('?'), false);
  assert.equal(titleStays('?subtitle=1'), false, 'another key that only holds the word');
  assert.equal(titleStays('?t=title'), false, 'the word as a value');
});

// Her words (2026-11-28), on `stargazing.tech/playground/?title/#koi-color`: "I'm
// on title but the koi pond doesn't have it"; "as I click through on the arrows
// or press space I need to see the title on all of them for my video." The
// address had a slash after the word, and the rule read the key as "title/".
test('the title stays however the address spells ?title: a trailing slash, capitals', () => {
  assert.equal(titleStays('?title/'), true, 'her address');
  assert.equal(titleStays('?title//'), true);
  assert.equal(titleStays('?Title'), true);
  assert.equal(titleStays('?TITLE/'), true);
  assert.equal(titleStays('?title=stay/'), true);
  assert.equal(titleStays('?hour=15&title/'), true);
  assert.equal(titleStays('?titles/'), false, 'still only the word itself');
});

// Her words (2026-11-28): "the koi pond is weirdly dark. what's up with that?"
// It was past midnight, and the pond wears the visitor's hour. `?hour=15` pins it.
test('the address can pin the scenes\' hour: ?hour=15', () => {
  assert.equal(clockHour('?hour=15'), 15);
  assert.equal(clockHour('?title&hour=15/'), 15, 'beside ?title, with the slash a browser leaves');
  assert.equal(clockHour('?Hour=6.5'), 6.5);
  assert.equal(clockHour('?hour=0'), 0);
  for (const none of ['', '?title', '?hour', '?hour=', '?hour=noon', '?hour=24', '?hour=-1', '?hours=3']) {
    assert.equal(clockHour(none), null, none);
  }
  const now = new Date(2026, 10, 28, 0, 45, 12);
  assert.equal(clockStart(now, null), now, 'no hour: the visitor\'s own clock');
  const at = clockStart(now, 15.5);
  assert.deepEqual([at.getFullYear(), at.getMonth(), at.getDate(), at.getHours(), at.getMinutes(), at.getSeconds()], [2026, 10, 28, 15, 30, 0]);
  assert.equal(now.getHours(), 0, 'the given date is not changed');
});

test('the data file: every scene once, with a thumbnail; start is a scene', () => {
  assert.ok(data.scenes.length > 0);
  assert.equal(new Set(data.scenes).size, data.scenes.length, 'no scene twice');
  for (const s of data.scenes) {
    assert.ok(existsSync(join(ROOT, '../dist/thumbs', `${s}.png`)), `Web/dist/thumbs/${s}.png`);
  }
  assert.ok(data.scenes.includes(data.start), `start "${data.start}"`);
  assert.ok(Number.isFinite(data.fps) && data.fps > 0 && data.fps <= 60, `fps ${data.fps}`);
  assert.ok(Number.isInteger(data.pixelPoints) && data.pixelPoints >= 1, `pixelPoints ${data.pixelPoints}`);
  assert.equal(typeof data.title, 'string');
  for (const name of Object.keys(data.titles ?? {})) assert.ok(data.scenes.includes(name), `titles names "${name}"`);
});

test('the data file: every link names a real scene and has a label, an href and a place', () => {
  for (const l of data.links ?? []) {
    assert.ok(data.scenes.includes(l.scene), `link on "${l.scene}"`);
    assert.ok(typeof l.label === 'string' && l.label.trim(), `label on ${l.scene}`);
    assert.ok(typeof l.href === 'string' && l.href.trim(), `href on ${l.scene}`);
    for (const p of [l, l.portrait].filter(Boolean)) {
      assert.ok(p.x >= 0 && p.x <= 1 && p.y >= 0 && p.y <= 1, `place on ${l.scene}`);
    }
  }
  assert.equal(usableLinks(data).length, (data.links ?? []).length, 'every link in the data is drawn');
});

test(
  "the data file: every scene is one the engine has (Web/dist/scenes.json)",
  { skip: existsSync(ENGINE_SCENES) ? false : 'no engine — Web/dist/scenes.json (Web/build.sh)' },
  () => {
    const names = new Set(engineSceneList(JSON.parse(readFileSync(ENGINE_SCENES, 'utf8'))).map((s) => s.name));
    for (const s of data.scenes) assert.ok(names.has(s), `the engine has no "${s}"`);
  },
);

test('"links": [] leaves no trace: no pills, no style, nothing', () => {
  assert.equal(linksMarkup([]), '');
  assert.equal(linksMarkup(usableLinks({ scenes: data.scenes, links: [] })), '');
  assert.equal(linksMarkup(usableLinks({ scenes: data.scenes })), '', 'the field gone altogether');
});

test('the pills: one link each, hidden until their scene is on screen, words escaped', () => {
  const html = linksMarkup([
    { scene: 'bonsai', label: 'a <b> & "c"', href: '/x?a=1&b=2', x: 0.5, y: 0.9 },
    { scene: 'koi-color', label: 'w', href: '/w', x: 0.25, y: 0.5, portrait: { x: 0.4, y: 0.6 } },
  ]);
  const links = [...html.matchAll(/<a\b[^>]*>/g)];
  assert.equal(links.length, 2);
  assert.ok(links.every(([a]) => /\bhidden\b/.test(a) && /class="pg-pill"/.test(a)));
  assert.match(html, /a &lt;b&gt; &amp; &quot;c&quot;/);
  assert.match(html, /href="\/x\?a=1&amp;b=2"/);
  assert.match(html, /--x:25%;--y:50%;--px:40%;--py:60%/);
  assert.equal(usableLinks({ scenes: ['a'], links: [{ scene: 'b', label: 'x', href: '/', x: 0, y: 0 }] }).length, 0, 'a link on a scene not played is dropped');
});

// ---------------------------------------------------------------------------
// The stand-in engine (src/scripts/playground/standin.ts): dev and tests only,
// but held to the same contract as the real one, so the page built against it
// is built against the contract.

test('the stand-in refuses what the engine refuses: a side under 64 or over 4096, a scene it lacks', async () => {
  const { createStandInEngine } = await mod('standin.ts');
  const engine = createStandInEngine(data.scenes);
  assert.equal(engine.minSide, 64);
  assert.equal(engine.maxSide, 4096);
  for (const [width, height] of [[64, 40], [40, 64], [63, 200], [200, 63], [4097, 200], [0, 0], [NaN, 100]]) {
    assert.throws(() => engine.createShow({ scene: 'bonsai', width, height }), RangeError, `${width} × ${height}`);
  }
  assert.throws(() => engine.createShow({ scene: 'nope', width: 240, height: 156 }), /no scene "nope"/);
  const show = engine.createShow({ scene: 'bonsai', width: 64, height: 64 });
  assert.throws(() => show.go('nope'), /no scene "nope"/, 'go refuses a scene it lacks');
  assert.equal(show.scene, 'bonsai', 'and stays where it is');
  assert.equal(engine.liveShows, 1);
  show.destroy();
  assert.equal(show.destroyed, true);
  assert.equal(show.scene, null, 'no scene after destroy');
  assert.equal(engine.liveShows, 0);
});

test('the stand-in keeps the engine contract: frames the right size, changing, a dissolve, a year that turns', async () => {
  const { createStandInEngine } = await mod('standin.ts');
  const engine = createStandInEngine(data.scenes);
  assert.deepEqual(engine.scenes.map((s) => s.name), data.scenes, "the page's own scenes, in its order");
  const show = engine.createShow({ scene: 'bonsai', width: 96, height: 64, fps: 30 });
  assert.equal(show.frame.length, 96 * 64 * 4);
  const before = Uint8ClampedArray.from(show.frame);
  for (let i = 0; i < 10; i++) show.step(1 / 30);
  assert.notDeepEqual(Uint8ClampedArray.from(show.frame), before, 'the picture moves');
  const phase = show.yearPhase();
  assert.ok(phase !== null && phase >= 0 && phase < 1, 'bonsai has a year');
  show.seekYear(seasonTarget(2));
  assert.equal(show.seeking, true);
  for (let i = 0; i < 40; i++) show.step(1 / 30);
  assert.equal(show.seeking, false);
  assert.equal(seasonOf(show.yearPhase()), 2, 'the year turned to autumn');
  show.go('reef');
  assert.equal(show.scene, 'reef');
  assert.equal(show.dissolving, true);
  for (let i = 0; i < 60; i++) show.step(1 / 30);
  assert.equal(show.dissolving, false);
  assert.equal(show.yearPhase(), null, 'reef has none');
  show.step(3600); // a long gap never throws
  show.destroy();
});

test("the stand-in takes its scenes' facts from the engine's own catalog (G4)", async () => {
  const { createStandInEngine } = await mod('standin.ts');
  // a catalog in the engine's shape (src/data/ambient-scenes.json): planets paints its own pointer, and
  // a seasonal scene the stand-in's own sets have never heard of
  const catalog = [
    { name: 'planets', title: 'Planets', group: 'places', color: true, seasonal: false, drawsPointer: true },
    { name: 'orchard', title: 'Orchard', group: 'seasons', color: true, seasonal: true, drawsPointer: true },
  ];
  const engine = createStandInEngine(['planets', 'orchard'], catalog);
  const info = (n) => engine.scenes.find((s) => s.name === n);
  assert.equal(info('planets').drawsPointer, true, 'planets paints its own pointer, as the engine says');
  assert.equal(info('orchard').seasonal, true, 'a seasonal scene the hand sets lack');
  const orchard = engine.createShow({ scene: 'orchard', width: 96, height: 64 });
  assert.notEqual(orchard.yearPhase(), null, 'so it has a year, and the page its glyphs');
  orchard.destroy();
  // the engine's own catalog, when it is copied in: every fact the page reads is the engine's
  if (existsSync(ENGINE_SCENES)) {
    const real = engineSceneList(JSON.parse(readFileSync(ENGINE_SCENES, 'utf8')));
    const withReal = createStandInEngine(data.scenes, real);
    for (const s of real.filter((r) => data.scenes.includes(r.name))) {
      const mine = withReal.scenes.find((x) => x.name === s.name);
      for (const f of ['group', 'color', 'seasonal', 'drawsPointer']) assert.equal(mine[f], s[f], `${s.name}: ${f}`);
    }
  }
});

test('the stand-in keeps a box to keep clear as the engine does: made with it, set, and nonsense read as none (VX-1100)', async () => {
  const { createStandInEngine } = await mod('standin.ts');
  const engine = createStandInEngine(data.scenes);
  const box = { x: 10.5, y: 20, width: 100, height: 30 };
  const show = engine.createShow({ scene: 'city', width: 160, height: 104, keepClear: box });
  assert.deepEqual(show.keepClear, box);
  assert.ok(Object.isFrozen(show.keepClear), 'its own copy');
  assert.equal(engine.createShow({ scene: 'city', width: 160, height: 104 }).keepClear, null, 'none by default');
  show.keepClear = null;
  assert.equal(show.keepClear, null);
  for (const nonsense of [{ x: 0, y: 0, width: 0, height: 5 }, { x: NaN, y: 0, width: 5, height: 5 }, 'box', 7]) {
    show.keepClear = nonsense;
    assert.equal(show.keepClear, null, JSON.stringify(nonsense));
  }
});

test('the stand-in ignores restart() mid-dissolve, as the engine does (G4)', async () => {
  const { createStandInEngine } = await mod('standin.ts');
  const show = createStandInEngine(data.scenes).createShow({ scene: 'bonsai', width: 96, height: 64, fps: 30 });
  show.go('reef');
  show.restart();
  assert.equal(show.scene, 'reef', 'restart mid-dissolve changes nothing');
  for (let i = 0; i < 60; i++) show.step(1 / 30);
  assert.equal(show.scene, 'reef', 'the dissolve lands where it was going');
  assert.equal(show.dissolving, false);
  show.restart();
  assert.equal(show.dissolving, true, 'once landed, restart starts the scene afresh');
  assert.equal(show.scene, 'reef');
  show.destroy();
});

test('the stand-in drops a seek in progress on go(), as the engine does (G4)', async () => {
  const { createStandInEngine } = await mod('standin.ts');
  const show = createStandInEngine(data.scenes).createShow({ scene: 'bonsai', width: 96, height: 64, fps: 30 });
  show.seekYear(seasonTarget(2));
  assert.equal(show.seeking, true);
  show.go('reef');
  assert.equal(show.seeking, false, 'the seek is dropped');
  for (let i = 0; i < 45; i++) show.step(1 / 30); // 1.5 s: past the dissolve, and past when the seek was due
  assert.equal(show.scene, 'reef');
  assert.equal(show.dissolving, false, 'no stale seek fires on the new scene');
  show.destroy();
});

// VX-1155 (R-A8): the contract says yearPhase(), while a seek runs, is the phase it is turning to. The stand-in read
// the year it stood at, so a page test of a refit mid-turn could not tell the page from the stand-in.
test('the stand-in reads the year being turned to while a turn runs, as the engine does (VX-1155)', async () => {
  const { createStandInEngine } = await mod('standin.ts');
  const show = createStandInEngine(data.scenes).createShow({ scene: 'valley', width: 96, height: 64, fps: 30, seed: 3 });
  show.step(1 / 30);
  const target = (seasonOf(show.yearPhase()) + 2.5) / 4 % 1;
  show.seekYear(target);
  show.step(1 / 30);
  assert.equal(show.seeking, true);
  assert.equal(show.yearPhase(), target, 'turning: the phase it is turning to');
  show.destroy();
});

// VX-1155 (R-A2): the stand-in keeps the contract's remake, so the page that asks it is built against the contract: a
// NEW show of the scene on screen (the one dissolving in, while one does) at another size, standing at its year, at
// its speed, with nothing turning; the show asked untouched; the engine's refusals.
test('the stand-in remakes a show as the engine does (VX-1155)', async () => {
  const { createStandInEngine } = await mod('standin.ts');
  const engine = createStandInEngine(data.scenes);
  const show = engine.createShow({ scene: 'bonsai', width: 96, height: 64, fps: 30, seed: 2 });
  show.speed = 8;
  for (let i = 0; i < 20; i++) show.step(1 / 30);
  const box = { x: 1, y: 2, width: 30, height: 10 };
  const r = show.remake({ width: 160, height: 104, keepClear: box });
  assert.notEqual(r, show);
  assert.deepEqual([r.scene, r.width, r.height, r.speed], ['bonsai', 160, 104, 8]);
  assert.equal(r.yearPhase(), show.yearPhase(), 'at its year');
  assert.deepEqual(r.keepClear, box);
  assert.equal(engine.liveShows, 2, 'the show asked is still alive');
  show.seekYear(seasonTarget(2));
  show.step(1 / 30);
  const turning = show.remake({ width: 96, height: 64 });
  assert.equal(turning.seeking, false);
  assert.equal(turning.yearPhase(), seasonTarget(2), 'mid-turn: where the turn was going');
  show.go('reef');
  const into = show.remake({ width: 96, height: 64 });
  assert.equal(into.scene, 'reef', 'mid-dissolve: the scene dissolving in');
  assert.equal(into.dissolving, false);
  assert.throws(() => show.remake({ width: 63, height: 200 }), RangeError);
  assert.equal(show.scene, 'reef', 'a refusal leaves the show standing');
  show.destroy();
  assert.throws(() => show.remake({ width: 96, height: 64 }), /destroyed/);
  for (const s of [r, turning, into]) s.destroy();
  assert.equal(engine.liveShows, 0);
});
