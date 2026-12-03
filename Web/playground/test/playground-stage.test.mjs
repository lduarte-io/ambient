// The stage in its box (VX-1100, note 3; carried from the site with the page, VX-1140):  node --test Web/playground/test/
//
// Her words (2026-11-28): "when I resize my browser window (i'm on firefox), sometimes the resized
// browser window shows different art underneath." Her screenshot: the planet's canvas and the title both
// at an older, smaller window's size, at rest; the strips the canvas left uncovered showing another
// scene's still. The stage (src/scripts/playground/stage.ts) rebuilt only on a `resize` or a
// ResizeObserver callback, 200 ms after the last one, and until then left the grown box uncovered. These
// run the real Stage over the dev stand-in engine (src/scripts/playground/standin.ts) in a small fake DOM:
// a host box whose size the test sets, a clock the test advances (animation frames and timers), and
// events only when the test sends them.
//
// In this repo: the sources are Web/playground/src/ (the site's src/scripts/playground/), the data
// Web/playground/playground.json (the site's src/data/playground.json). Paths in the comments are the site's.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const data = JSON.parse(readFileSync(join(ROOT, 'playground.json'), 'utf8'));
const mod = (p) => import(new URL(`../src/${p}`, import.meta.url).href);

// ---------------------------------------------------------------------------
// A fake DOM: just what the stage touches.

// a CSS length the stage writes: `123.5px`, or `max(123.5px, 100%)` (100% of the host's side)
const len = (v, whole) => {
  if (typeof v !== 'string') return NaN;
  const m = v.match(/^max\(([\d.]+)px,\s*100%\)$/);
  if (m) return Math.max(Number(m[1]), whole);
  return v.endsWith('px') ? Number(v.slice(0, -2)) : NaN;
};
class FakeElement {
  constructor(tag) {
    this.tagName = tag;
    this.style = {};
    this.dataset = {};
    this.attributes = {};
    this.children = [];
    this.listeners = {};
    this.parentElement = null;
    this.rectReads = 0;
    this.rect = { left: 0, top: 0, width: 0, height: 0 };
  }
  setAttribute(k, v) { this.attributes[k] = String(v); }
  getAttribute(k) { return this.attributes[k] ?? null; }
  removeAttribute(k) { delete this.attributes[k]; }
  appendChild(c) { this.children.push(c); c.parentElement = this; return c; }
  remove() { if (this.parentElement) this.parentElement.children = this.parentElement.children.filter((c) => c !== this); this.parentElement = null; }
  addEventListener(t, fn) { (this.listeners[t] ??= []).push(fn); }
  removeEventListener(t, fn) { this.listeners[t] = (this.listeners[t] ?? []).filter((f) => f !== fn); }
  getContext() { return { putImageData() {} }; }
  getBoundingClientRect() {
    this.rectReads++;
    if (this.tagName === 'canvas') {
      // layout: the canvas's CSS size against its host's box, as the browser would lay it out now
      const host = this.parentElement?.rect ?? { width: 0, height: 0 };
      const w = len(this.style.width, host.width), h = len(this.style.height, host.height);
      return { left: 0, top: 0, width: w, height: h, right: w, bottom: h };
    }
    const r = this.rect;
    return { ...r, right: r.left + r.width, bottom: r.top + r.height };
  }
}

const clock = {
  now: 0,
  timers: [],
  frames: [],
  nextId: 1,
};
function setFakeTimeout(fn, ms = 0) {
  const id = clock.nextId++;
  clock.timers.push({ id, at: clock.now + ms, fn });
  return id;
}
function clearFakeTimeout(id) { clock.timers = clock.timers.filter((t) => t.id !== id); }
const windowListeners = {};
const documentListeners = {};
globalThis.window = {
  devicePixelRatio: 2,
  setTimeout: setFakeTimeout,
  clearTimeout: clearFakeTimeout,
  addEventListener(t, fn) { (windowListeners[t] ??= []).push(fn); },
  removeEventListener(t, fn) { windowListeners[t] = (windowListeners[t] ?? []).filter((f) => f !== fn); },
};
globalThis.document = {
  hidden: false,
  createElement: (tag) => new FakeElement(tag),
  addEventListener(t, fn) { (documentListeners[t] ??= []).push(fn); },
  removeEventListener(t, fn) { documentListeners[t] = (documentListeners[t] ?? []).filter((f) => f !== fn); },
};
globalThis.requestAnimationFrame = (fn) => { const id = clock.nextId++; clock.frames.push({ id, fn }); return id; };
globalThis.cancelAnimationFrame = (id) => { clock.frames = clock.frames.filter((f) => f.id !== id); };
globalThis.matchMedia = () => ({ addEventListener() {}, removeEventListener() {} });
globalThis.ImageData = class { constructor(d, w, h) { this.data = d; this.width = w; this.height = h; } };
const observers = { resize: [], intersection: [] };
globalThis.ResizeObserver = class { constructor(cb) { this.cb = cb; observers.resize.push(this); } observe() {} disconnect() { this.cb = null; } };
globalThis.IntersectionObserver = class { constructor(cb) { this.cb = cb; observers.intersection.push(this); } observe() {} disconnect() {} };

/** Advance the fake clock by `ms`: a display at 60 Hz (animation frames), timers as they fall due. */
function advance(ms) {
  const end = clock.now + ms;
  while (clock.now < end) {
    clock.now = Math.min(end, clock.now + 1000 / 60);
    for (;;) {
      const due = clock.timers.filter((t) => t.at <= clock.now).sort((a, b) => a.at - b.at)[0];
      if (!due) break;
      clearFakeTimeout(due.id);
      due.fn();
    }
    const frames = clock.frames;
    clock.frames = [];
    for (const f of frames) f.fn(performance.now() + clock.now);
  }
}
/** The browser's own signals that a box changed: a window resize, and the observer on the host. */
function sendResizeEvents() {
  for (const fn of windowListeners.resize ?? []) fn({});
  for (const o of observers.resize) o.cb?.([]);
}

const { Stage } = await mod('stage.ts');
const { createStandInEngine } = await mod('standin.ts');
const { fitScene } = await mod('fit.ts');

function makeStage(opts = {}, { rect = { left: 0, top: 0, width: 1440, height: 900 }, dpr = 2 } = {}) {
  clock.timers = [];
  clock.frames = [];
  observers.resize = [];
  for (const k of Object.keys(windowListeners)) delete windowListeners[k];
  for (const k of Object.keys(documentListeners)) delete documentListeners[k];
  document.hidden = false;
  window.devicePixelRatio = dpr;
  const host = new FakeElement('div');
  host.rect = { ...rect };
  const engine = createStandInEngine(data.scenes);
  const stage = new Stage(engine, { host, scene: 'planets', fps: data.fps, pixelPoints: data.pixelPoints, touch: 'own', ...opts });
  stage.play();
  advance(100);
  return { stage, host, canvas: stage.canvas, engine };
}
const covers = (canvas, host) => {
  const c = canvas.getBoundingClientRect(), h = host.rect;
  return c.width >= h.width - 0.01 && c.height >= h.height - 0.01;
};
const fitted = (stage, host) =>
  fitScene({ boxWidth: host.rect.width, boxHeight: host.rect.height, devicePixelRatio: window.devicePixelRatio, pixelPoints: data.pixelPoints, minSide: 64 });

test('the stage starts covering its box at its own fit (the fake DOM is sound)', () => {
  const { stage, host, canvas } = makeStage();
  assert.ok(covers(canvas, host));
  assert.deepEqual([stage.fit.width, stage.fit.height, stage.fit.k], [480, 300, 6]);
  assert.ok(clock.frames.length > 0, 'it is playing');
  stage.destroy();
});

test('a box that grows is covered by layout alone, before any event or script runs (a paint mid-resize)', () => {
  // Headless Firefox's screenshot mid-resize paints the new layout before the resize event or the
  // observer has run; a live resize on macOS can paint that way too. The canvas's own CSS covers its host.
  const { stage, host, canvas } = makeStage();
  host.rect = { left: 0, top: 0, width: 1720, height: 430 };
  assert.ok(covers(canvas, host), `no event yet: canvas ${JSON.stringify(canvas.getBoundingClientRect())} over a ${host.rect.width} × ${host.rect.height} box`);
  assert.equal(canvas.style.objectFit, 'cover', 'stretched keeping its shape');
  assert.equal(canvas.style.objectPosition, '0px 0px', 'from the top left, as the rebuilt picture sits');
  host.rect = { left: 0, top: 0, width: 1100, height: 1300 };
  assert.ok(covers(canvas, host), 'taller too');
  stage.destroy();
});

test('a box that grows is covered at once, before the rebuild: no strip is ever left showing what is under the canvas', () => {
  const { stage, host, canvas } = makeStage();
  const before = { w: stage.show.width, h: stage.show.height };
  host.rect = { left: 0, top: 0, width: 1720, height: 430 }; // her wide, short window
  sendResizeEvents();
  assert.ok(covers(canvas, host), `at once: canvas ${JSON.stringify(canvas.getBoundingClientRect())} over a ${host.rect.width} × ${host.rect.height} box`);
  assert.deepEqual({ w: stage.show.width, h: stage.show.height }, before, 'the old picture, stretched: the rebuild waits for the resize to settle');
  advance(400);
  const f = fitted(stage, host);
  assert.deepEqual([stage.show.width, stage.show.height], [f.width, f.height], 'then the rebuild at the new size');
  assert.ok(covers(canvas, host));
  stage.destroy();
});

test('the stage notices by itself that its box changed, with no event at all, and rebuilds at the new size', () => {
  const { stage, host, canvas } = makeStage();
  host.rect = { left: 0, top: 0, width: 1720, height: 430 };
  // no resize event, no observer callback: only time passes
  advance(1500);
  const f = fitted(stage, host);
  assert.deepEqual([stage.show.width, stage.show.height, stage.fit.k], [f.width, f.height, f.k], 'rebuilt at the box it is in');
  assert.ok(covers(canvas, host));
  stage.destroy();
});

test('it notices with no timer from the events either: the events arrive, their timer never runs', () => {
  const { stage, host, canvas } = makeStage();
  host.rect = { left: 0, top: 0, width: 1720, height: 430 };
  const before = new Set(clock.timers.map((t) => t.id));
  sendResizeEvents();
  clock.timers = clock.timers.filter((t) => before.has(t.id)); // whatever the events scheduled never fires
  advance(1500);
  const f = fitted(stage, host);
  assert.deepEqual([stage.show.width, stage.show.height], [f.width, f.height]);
  assert.ok(covers(canvas, host));
  stage.destroy();
});

test('when it has fitted a new box, it tells the page (the title follows the same signal)', () => {
  let told = 0;
  const { stage, host } = makeStage({ onRefit: () => told++ });
  host.rect = { left: 0, top: 0, width: 1720, height: 430 };
  advance(1500); // noticed by itself
  assert.equal(told, 1);
  host.rect = { left: 0, top: 0, width: 1300, height: 800 };
  sendResizeEvents();
  advance(400);
  assert.equal(told, 2, 'and after an ordinary resize');
  advance(2000);
  assert.equal(told, 2, 'once per change');
  stage.destroy();
});

// VX-1100, note 6: the show is told the box the title over it may occupy, for the size it is made at — and a
// show remade at a new size is made with the new size's box (the page's rule is ./title-pixels.ts; here a
// stand-in rule that depends on the fit, so a stale box shows).
test("the show is made with the page's box for its fit, and remade at a new size with the new size's box", () => {
  const rule = (fit) => ({ x: fit.width / 4, y: fit.height * 0.3, width: fit.width / 2, height: fit.height / 5 });
  const asked = [];
  const { stage, host } = makeStage({ keepClear: (fit) => (asked.push(fit), rule(fit)) });
  assert.deepEqual(stage.show.keepClear, rule(stage.fit), 'made with it, from the first frame');
  assert.equal(asked.length, 1);
  const first = stage.show;
  host.rect = { left: 0, top: 0, width: 1720, height: 430 };
  sendResizeEvents();
  advance(400);
  assert.notEqual(stage.show, first, 'remade');
  assert.deepEqual([stage.show.width, stage.show.height], [stage.fit.width, stage.fit.height]);
  assert.deepEqual(stage.show.keepClear, rule(stage.fit), "remade with the new size's box");
  assert.notDeepEqual(stage.show.keepClear, rule({ width: 480, height: 300 }), 'not the old one');
  stage.destroy();
});

// VX-1100, ladder round 3, H1 (R-RV-6): on a phone the stage is the largest viewport (100lvh), which a browser's
// bar does not change, so the show is not remade when the bar comes or goes. The page lays its title out on that
// same box (./title-pixels.ts stageTitleBox), and hands each show the title's box on it (stageKeepClear, the one
// composition page.ts calls: H2). Round 3's probe, in both orders: a show built while the window is the stage's
// height and then the bar shows, and built while the bar shows and then it hides — the show kept, the stage telling
// the page of no new box (so the page draws nothing again), and the title, laid out where the page now lays it,
// inside the box the show was made with. Red on the composition before (the title on the window's height).
test("a browser's bar coming or going keeps the show, and the title the page lays out is inside the box it was made with, in either order (R-RV-6)", async () => {
  const { titlePlacement, titleBounds, stageTitleBox, stageKeepClear, cssBoxToScene } = await mod('title-pixels.ts');
  const contains = (b, a) => a.x >= b.x - 1e-9 && a.y >= b.y - 1e-9 && a.x + a.width <= b.x + b.width + 1e-9 && a.y + a.height <= b.y + b.height + 1e-9;
  const faces = [2.6, 5.2, 7.5].map((a) => (px) => ({ width: a * px, ascent: 0.78 * px, descent: 0.25 * px }));
  const cases = [];
  for (const [vw, vh, dpr, bars] of [[844, 390, 3, [56, 100]], [390, 844, 3, [56, 100]], [800, 360, 3, [56, 100]], [667, 375, 2, [56, 100]]]) {
    for (const bar of bars) {
      cases.push({ vw, vh, dpr, bar, first: vh, then: vh - bar, order: 'built with no bar, then the bar shows' });
      cases.push({ vw, vh, dpr, bar, first: vh - bar, then: vh, order: 'built with the bar showing, then it hides' });
    }
  }
  try {
    for (const c of cases) {
      const where = `${c.vw} × ${c.vh} @${c.dpr}, a bar of ${c.bar}, ${c.order}`;
      window.innerWidth = c.vw;
      window.innerHeight = c.first;
      let refits = 0;
      const told = [];
      // what page.ts hands the stage: the title's box on the box the stage fitted the show to
      const page = (fit, box) => (told.push(box), stageKeepClear(box, fit.k, null));
      const { stage, host } = makeStage({ keepClear: page, onRefit: () => refits++ },
        { rect: { left: 0, top: 0, width: c.vw, height: c.vh }, dpr: c.dpr }); // the stage held at 100lvh
      assert.deepEqual(told[0], { width: c.vw, height: c.vh, devicePixelRatio: c.dpr }, `${where}: the stage tells the page its own box`);
      const made = stage.show;
      const given = stage.show.keepClear;
      // the bar comes or goes: the window's height changes, the stage's box does not; the browser's signals arrive
      window.innerHeight = c.then;
      sendResizeEvents();
      advance(1500);
      sendResizeEvents();
      advance(1500);
      assert.equal(stage.show, made, `${where}: the show is kept, not remade`);
      assert.equal(refits, 0, `${where}: the stage tells the page of no new box, so the title is not drawn again`);
      // where the page now lays the title out, and the title's box there
      const box = host.getBoundingClientRect();
      const l = stageTitleBox({ width: box.width, height: box.height, devicePixelRatio: window.devicePixelRatio }, stage.fit.k);
      const now = cssBoxToScene(titleBounds(l), stage.fit.k, window.devicePixelRatio);
      assert.ok(contains(given, now), `${where}: the title's box ${JSON.stringify(now)} inside the box the show was given ${JSON.stringify(given)}`);
      for (const measure of faces) {
        const p = titlePlacement(measure, l);
        const drawn = cssBoxToScene({ left: p.left, top: p.top, width: p.cssWidth, height: p.cssHeight }, stage.fit.k, window.devicePixelRatio);
        assert.ok(contains(given, drawn), `${where}: the title as drawn ${JSON.stringify(drawn)} inside ${JSON.stringify(given)}`);
      }
      stage.destroy();
    }
  } finally {
    delete window.innerWidth;
    delete window.innerHeight;
  }
});

// The page's box for each show is that one composition on the box the stage hands it: at the first build, when the
// title leaves and comes back (a scene the engine lacks), and for a show remade at a new box (the phone turned),
// where the stage tells the page once (the title follows: page.ts draws it on that box).
test("each show is made with the title's box on the stage's own box, and a show remade at a new box with that box's (R-RV-6)", async () => {
  const { stageKeepClear } = await mod('title-pixels.ts');
  const told = [];
  let refits = 0;
  const page = (fit, box) => (told.push(box), stageKeepClear(box, fit.k, null));
  const { stage, host } = makeStage({ keepClear: page, onRefit: () => refits++ }, { rect: { left: 0, top: 0, width: 844, height: 390 }, dpr: 3 });
  assert.deepEqual(told, [{ width: 844, height: 390, devicePixelRatio: 3 }]);
  const kept = stage.show.keepClear;
  assert.deepEqual(kept, stageKeepClear({ width: 844, height: 390, devicePixelRatio: 3 }, stage.fit.k), 'made with it');
  stage.refreshKeepClear();
  assert.deepEqual(told.at(-1), { width: 844, height: 390, devicePixelRatio: 3 }, 'asked again with the same box');
  assert.deepEqual(stage.show.keepClear, kept);
  const first = stage.show;
  host.rect = { left: 0, top: 0, width: 390, height: 844 };
  sendResizeEvents();
  advance(400);
  assert.notEqual(stage.show, first, 'turned: remade');
  assert.equal(refits, 1, 'and the page told once');
  assert.deepEqual(told.at(-1), { width: 390, height: 844, devicePixelRatio: 3 });
  assert.deepEqual(stage.show.keepClear, stageKeepClear({ width: 390, height: 844, devicePixelRatio: 3 }, stage.fit.k), "with the new box's");
  stage.destroy();
});

// VX-1100, ladder round 4, J1: once a show stands, the stage's word (onRefit) is what draws the title again, and the
// stage spoke only when its box had moved half a CSS px from the box it last FITTED, which moved quietly at every refit
// under that. So settled steps under half a pixel (one device pixel, at a pixel ratio over 2) added up: the show was
// remade at the box as it then was and the page never told, the title left on the box it was last drawn on (the
// reviewer's probe, 1152 × 720 @2.5 in 0.4 px steps: rebuilds, no word; 250 steps of the width left the title 16.4
// scene px outside the show's box). Now the stage tells the page of every rebuild, and whenever its box is half a CSS
// px or more from the box it last TOLD; the page then draws the title on the stage's box and hands the show its box
// again (page.ts's onRefit, as here). The control, half-pixel steps at 2×, is told at every step, as before.
test('the stage tells the page of every rebuild, and whenever its box is half a pixel from the box it last told (J1)', async () => {
  const { titlePlacement, stageTitleBox, stageKeepClear, cssBoxToScene } = await mod('title-pixels.ts');
  const contains = (b, a) => a.x >= b.x - 1e-9 && a.y >= b.y - 1e-9 && a.x + a.width <= b.x + b.width + 1e-9 && a.y + a.height <= b.y + b.height + 1e-9;
  const outside = (b, a) => Math.max(0, b.x - a.x, a.x + a.width - (b.x + b.width), b.y - a.y, a.y + a.height - (b.y + b.height));
  const face = (px) => ({ width: 5.2 * px, ascent: 0.78 * px, descent: 0.25 * px });
  for (const [W, H, dpr, dw, dh, steps, everyStep] of [[1152, 720, 2.5, 0, -0.4, 100, false], [1152, 720, 2.5, -0.4, 0, 250, false],
    [1440, 900, 2, -0.5, 0, 100, true]]) {
    const where = `${W} × ${H} @${dpr}, ${steps} steps of ${dw || dh} px`;
    let made = null;
    let reports = 0;
    let told = { width: W, height: H, devicePixelRatio: dpr }; // the page draws its title on the box the show is first made at
    const page = (fit, box) => stageKeepClear(box, fit.k, null);
    const onRefit = () => {
      reports++;
      // what page.ts's onRefit does: the title drawn on the stage's box, and the show handed its box again
      const r = made.host.getBoundingClientRect();
      told = { width: r.width, height: r.height, devicePixelRatio: window.devicePixelRatio };
      made.stage.refreshKeepClear();
    };
    made = makeStage({ keepClear: page, onRefit }, { rect: { left: 0, top: 0, width: W, height: H }, dpr });
    const { stage, host } = made;
    let rebuilds = 0;
    let last = stage.show;
    let madeWith = stage.show.keepClear; // the box the show on screen was made with
    for (let i = 1; i <= steps; i++) {
      const before = { reports, told };
      host.rect = { left: 0, top: 0, width: host.rect.width + dw, height: host.rect.height + dh };
      sendResizeEvents();
      advance(300);
      const rebuilt = stage.show !== last;
      if (rebuilt) (rebuilds++, (last = stage.show), (madeWith = stage.show.keepClear));
      const drift = Math.max(Math.abs(host.rect.width - before.told.width), Math.abs(host.rect.height - before.told.height));
      const should = rebuilt || drift >= 0.5;
      assert.equal(reports - before.reports, should ? 1 : 0,
        `${where}, step ${i}: ${rebuilt ? 'remade' : 'not remade'}, ${drift.toFixed(2)} px from the box last told: ${should ? 'told once' : 'not told'}`);
    }
    if (everyStep) assert.equal(reports, steps, `${where}: told at every step, as before`);
    else assert.ok(rebuilds > 0 && reports < steps, `${where}: ${rebuilds} rebuilds and ${reports} reports, not one at every step`);
    // the title as the page now draws it (on the box last told, at the show's scene pixel), in the show's scene pixels
    const l = stageTitleBox(told, stage.fit.k);
    const p = titlePlacement(face, l);
    const drawn = cssBoxToScene({ left: p.left, top: p.top, width: p.cssWidth, height: p.cssHeight }, stage.fit.k, dpr);
    assert.ok(contains(stage.show.keepClear, drawn), `${where}: the title ${JSON.stringify(drawn)} inside the box the show holds ${JSON.stringify(stage.show.keepClear)}`);
    // and within the city's margin (4 scene px) of the box the scene on screen was made with
    assert.ok(outside(madeWith, drawn) <= 4, `${where}: the title ${outside(madeWith, drawn).toFixed(2)} scene px outside the box the show was made with`);
    stage.destroy();
  }
});

// J1 on the stage's own road (note 3: it reads its box twice a second, for a browser that sends no word): a step under
// half a pixel with the browser's signals refits without a word; a second, with no signal at all, half a pixel from the
// box last told though under it from the box last fitted, is told by the stage's own check.
test('the stage tells the page, by its own check with no event, of a box half a pixel from the box it last told (J1)', () => {
  let reports = 0;
  const { stage, host } = makeStage({ onRefit: () => reports++ }, { rect: { left: 0, top: 0, width: 1152, height: 720 }, dpr: 2.5 });
  const show = stage.show;
  host.rect = { left: 0, top: 0, width: 1152, height: 719.6 };
  sendResizeEvents();
  advance(300);
  assert.equal(reports, 0, 'refitted, under half a pixel from the box last told: not told');
  host.rect = { left: 0, top: 0, width: 1152, height: 719.2 }; // no event
  advance(1500);
  assert.equal(stage.show, show, 'the same fit: not remade');
  assert.equal(reports, 1, 'its own check finds the box 0.8 px from the box last told: told');
  advance(2000);
  assert.equal(reports, 1, 'once');
  stage.destroy();
});

// VX-1100, ladder round 4, J2: R-RV-6 holds only if the title's drawing and the box a show keeps clear both come from
// the stage's own box. That code was page.ts's, guarded by a scan of its text alone (which a title read off
// `visualViewport` would pass); it is now ./stage-title.ts, run here with the stage's box held still while every other
// size a page could read moves: the window's inner size, its visual viewport, the document element's client size and
// the screen (a phone's bar showing, a tall bar, a pinch zoom). The title's layout, the box it is drawn for and the
// box a show keeps clear stay the ones on the stage's box, before the show and with one.
test("the page's title code reads the stage's own box, whatever the window's sizes and its visual viewport do (J2)", async () => {
  const { stageTitle } = await mod('stage-title.ts');
  const { stageTitleBox, stageKeepClear } = await mod('title-pixels.ts');
  const ratio = window.devicePixelRatio;
  const names = ['innerWidth', 'innerHeight', 'visualViewport', 'screen'];
  const sizes = (w, h) => {
    for (const g of [window, globalThis]) { // in a browser the window is the global object
      Object.assign(g, { innerWidth: w, innerHeight: h, visualViewport: { width: w, height: h, scale: 1, offsetLeft: 0, offsetTop: 0 },
        screen: { width: w, height: h, availWidth: w, availHeight: h } });
    }
    document.documentElement = { clientWidth: w, clientHeight: h };
  };
  try {
    for (const [vw, vh, dpr] of [[844, 390, 3], [390, 844, 3], [1440, 900, 2], [1152, 720, 2.5]]) {
      window.devicePixelRatio = dpr;
      const host = new FakeElement('div');
      host.rect = { left: 0, top: 0, width: vw, height: vh }; // the stage, held at its box (100lvh)
      const show = fitScene({ boxWidth: vw, boxHeight: vh, devicePixelRatio: dpr, pixelPoints: data.pixelPoints, minSide: 64 });
      for (const fit of [null, show]) {
        const t = stageTitle({ host, pixelPoints: data.pixelPoints, fit: () => fit, mono: () => false, up: () => true, subtitle: () => null });
        const k = fit?.k ?? fitScene({ boxWidth: vw, boxHeight: vh, devicePixelRatio: dpr, pixelPoints: data.pixelPoints }).k;
        const on = { width: vw, height: vh, devicePixelRatio: dpr };
        const want = { layout: { ...stageTitleBox(on, k), mono: false }, box: stageKeepClear(on, show.k, null) };
        for (const [w, h] of [[vw, vh], [vw, vh - 56], [vw, vh - 100], [vw - 15, vh - 56], [Math.round(vw * 0.6), Math.round(vh * 0.6)]]) {
          sizes(w, h);
          const where = `${vw} × ${vh} @${dpr}, ${fit ? 'with a show' : 'before the show'}, the window and its visual viewport ${w} × ${h}`;
          const now = t.now();
          assert.deepEqual(now.on, { width: vw, height: vh, devicePixelRatio: dpr }, `${where}: drawn for the stage's box`);
          assert.equal(now.k, k, `${where}: at the stage's scene pixel`);
          assert.deepEqual(t.layout(now), want.layout, `${where}: the title's layout`);
          assert.deepEqual(t.keepClear(show, null), want.box, `${where}: the box a show keeps clear`);
        }
      }
    }
  } finally {
    for (const g of [window, globalThis]) for (const n of names) delete g[n];
    delete document.documentElement;
    window.devicePixelRatio = ratio;
  }
});

// VX-1100, ladder round 4, J4: the box the stage hands the page (StageBox) carried no pixel ratio, so the page laid
// each show's box out at a fresh read of the window's: a ratio changed after the fit (the window moved to another
// screen, a zoom) and asked again before the stage had refitted gave a box for a ratio the show was not fitted at. The
// box carries the ratio it was fitted at, and the page's box (./stage-title.ts keepClear) is laid out at it.
test("the box refreshKeepClear hands back keeps the ratio the show was fitted at until the stage refits (J4)", async () => {
  const { stageTitle } = await mod('stage-title.ts');
  const { stageKeepClear } = await mod('title-pixels.ts');
  let made = null;
  const t = stageTitle({ host: { getBoundingClientRect: () => made.host.getBoundingClientRect() }, pixelPoints: data.pixelPoints,
    fit: () => made?.stage.fit ?? null, mono: () => false, up: () => true, subtitle: () => null });
  made = makeStage({ keepClear: t.keepClear }, { rect: { left: 0, top: 0, width: 844, height: 390 }, dpr: 3 });
  const { stage } = made;
  const kept = stage.show.keepClear;
  window.devicePixelRatio = 2; // the window on another screen: no word from the browser yet
  stage.refreshKeepClear();
  assert.deepEqual(stage.show.keepClear, kept, 'asked again before the stage has refitted: the box at the ratio the show was fitted at');
  sendResizeEvents();
  advance(400);
  assert.equal(stage.fit.k, 6, 'refitted at 2×');
  assert.notDeepEqual(stage.show.keepClear, kept, 'then the box follows the new fit');
  assert.deepEqual(stage.show.keepClear, stageKeepClear({ width: 844, height: 390, devicePixelRatio: 2 }, 6, null), 'at the ratio it was refitted at');
  stage.destroy();
});

test('when the title leaves, the stage tells the show, and remakes nothing', () => {
  let up = true;
  const { stage } = makeStage({ keepClear: (fit) => (up ? { x: 1, y: 2, width: fit.width / 2, height: 9 } : null) });
  const show = stage.show;
  assert.ok(show.keepClear);
  up = false;
  stage.refreshKeepClear();
  assert.equal(stage.show, show, 'the same show');
  assert.equal(show.keepClear, null);
  stage.destroy();
});

test('cheap: a still box is read at most twice a second while playing, never while hidden', () => {
  const { stage, host } = makeStage();
  host.rectReads = 0;
  advance(2000);
  assert.ok(host.rectReads <= 5, `${host.rectReads} reads of the host's box in 2 s at 60 frames a second`);
  document.hidden = true;
  for (const fn of documentListeners.visibilitychange ?? []) fn({});
  host.rectReads = 0;
  advance(2000);
  assert.equal(host.rectReads, 0, 'hidden: nothing');
  assert.equal(clock.frames.length, 0, 'and no frames');
  stage.destroy();
  host.rectReads = 0;
  advance(2000);
  assert.equal(host.rectReads, 0, 'destroyed: nothing');
  assert.equal(clock.timers.length, 0, 'no timer left behind');
});

// VX-1155. Her words (2026-12-02): "whenever I resize the screen, it changes what season i was on." A refit that
// remade the show (build → engine.createShow at the new size) carried the speed and nothing else, so the new show
// stood wherever a fresh one stands in its year. A refit carries the year: the new show's first frame stands where
// the old show stood — and while a turn of the year is under way, where the year is turning to. The tolerance: a
// build steps the new show once (1/fps of real time) before its first frame, 1/(30 · 120) ≈ 2.8e-4 of the
// stand-in's 120-second year at 1×; a year from a fresh seed is anywhere in it.
/** The old show's phase at the moment the stage makes the new one (it is still alive then), however it makes it:
 *  by remaking the live show, or — the page before VX-1155 — by asking the engine for a new one. */
function watchRebuilds(stage, engine, seen) {
  const watch = (show) => {
    if (show && typeof show.remake === 'function') {
      const remake = show.remake;
      show.remake = (o) => { seen.remakes++; seen.at = show.yearPhase(); return watch(remake.call(show, o)); };
    }
    return show;
  };
  const create = engine.createShow;
  engine.createShow = (o) => { seen.creates++; seen.at = stage.show?.yearPhase() ?? null; return watch(create.call(engine, o)); };
  watch(stage.show);
}

test('a refit that remakes the show keeps its place in its year, in every season and mid-turn (VX-1155)', () => {
  const apart = (a, b) => { const d = Math.abs(a - b) % 1; return Math.min(d, 1 - d); };
  const TOLERANCE = 1e-3;
  const boxes = [{ width: 1720, height: 430 }, { width: 390, height: 844 }, { width: 1440, height: 900 }];
  for (const scene of ['tea-garden', 'valley', 'high-country', 'city', 'bonsai']) {
    let made = null;
    let after = null;
    made = makeStage({ scene, onRefit: () => { after = made.stage.show.yearPhase(); } });
    const { stage, host, engine } = made;
    const seen = { at: null, remakes: 0, creates: 0 };
    watchRebuilds(stage, engine, seen);
    let k = 0;
    const resize = () => {
      const b = boxes[k++ % boxes.length];
      host.rect = { left: 0, top: 0, ...b };
      after = null;
      seen.at = null;
      const old = stage.show;
      sendResizeEvents();
      advance(400);
      assert.notEqual(stage.show, old, `${scene}: remade at ${b.width} × ${b.height}`);
    };
    for (let season = 0; season < 4; season++) {
      const target = (season + 0.5) / 4;
      stage.show.seekYear(target);
      advance(2500); // the turn lands and its dissolve is over
      assert.equal(stage.show.seeking, false, `${scene}: the turn to ${target} has landed`);
      for (let twice = 0; twice < 2; twice++) {
        resize();
        const at = seen.at;
        assert.ok(at !== null && after !== null, `${scene}: a year before and after`);
        assert.ok(apart(at, after) <= TOLERANCE, `${scene}, season ${season}, resize ${twice + 1}: stood at ${at}, remade at ${after}`);
      }
    }
    // mid-turn: the year carried is the one being turned to
    const turningTo = (Math.floor((stage.show.yearPhase() ?? 0) * 4) + 2.5) / 4 % 1;
    stage.show.seekYear(turningTo);
    advance(50);
    assert.equal(stage.show.seeking, true, `${scene}: turning`);
    resize();
    assert.ok(after !== null && apart(turningTo, after) <= TOLERANCE, `${scene}: remade mid-turn at ${after}, the year turning to ${turningTo}`);
    stage.destroy();
  }
});

// VX-1155 (R-A2): what survives a rebuild is decided in one place, the engine's remake, and the page learns nothing of
// years: a show made in place of a live one is that show remade; the engine is asked for a new show only when there is
// none. (The page used to ask for a new one at every refit, and carry the speed itself.)
test('a refit asks the live show to remake itself; the engine makes a new show only when there is none (VX-1155)', () => {
  const { stage, host, engine } = makeStage({ scene: 'valley' });
  const seen = { at: null, remakes: 0, creates: 0 };
  watchRebuilds(stage, engine, seen);
  stage.show.speed = 8;
  for (const b of [{ width: 1720, height: 430 }, { width: 390, height: 844 }]) {
    host.rect = { left: 0, top: 0, ...b };
    sendResizeEvents();
    advance(400);
  }
  assert.equal(seen.creates, 0, 'never a new show in place of a live one');
  assert.equal(seen.remakes, 2, 'the live show remade at each refit');
  assert.equal(stage.show.speed, 8, 'the speed carried by the remake');
  stage.destroy();
});
