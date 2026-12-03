// Web/playground/playground.js — BUILT by Web/playground/build.sh from src/ (esbuild): edit src/, then run it.

// playground.json
var playground_default = {
  title: "ambient",
  subtitle: "",
  start: "planets",
  fps: 30,
  pixelPoints: 3,
  scenes: [
    "planets",
    "koi-color",
    "koi-ripple",
    "jellyfish",
    "reef",
    "tea-garden",
    "bonsai",
    "valley",
    "high-country",
    "city",
    "starlings",
    "fireflies",
    "night-sky",
    "rain",
    "sand-garden"
  ],
  titles: {
    planets: "planets",
    "koi-color": "colorful koi pond",
    "koi-ripple": "black and white koi pond",
    jellyfish: "jellyfish",
    reef: "reef",
    "tea-garden": "japanese garden",
    bonsai: "bonsai tree",
    valley: "valley",
    "high-country": "seasons in the high mountain",
    city: "city",
    starlings: "birds at sunset",
    fireflies: "fireflies",
    "night-sky": "night sky",
    rain: "rain",
    "sand-garden": "zen garden"
  },
  links: [],
  repo: "https://github.com/lduarte-io/ambient"
};

// src/address.ts
function asked(search) {
  const trim = (s) => s.replace(/\/+$/, "");
  const out = /* @__PURE__ */ new Map();
  for (const [key, value] of new URLSearchParams(search)) out.set(trim(key).toLowerCase(), trim(value));
  return out;
}
function titleStays(search) {
  return asked(search).has("title");
}
function clockHour(search) {
  const raw = asked(search).get("hour");
  if (raw === void 0 || raw.trim() === "") return null;
  const hour = Number(raw);
  return Number.isFinite(hour) && hour >= 0 && hour < 24 ? hour : null;
}
function clockStart(now, hour) {
  if (hour === null) return now;
  const at = new Date(now);
  at.setHours(Math.floor(hour), Math.floor(hour % 1 * 60), 0, 0);
  return at;
}

// src/config.ts
function startScene(hash, data) {
  const raw = hash.replace(/^#/, "");
  let wanted = raw;
  try {
    wanted = decodeURIComponent(raw);
  } catch {
  }
  wanted = wanted.trim();
  if (wanted && data.scenes.includes(wanted)) return wanted;
  return data.scenes.includes(data.start) ? data.start : data.scenes[0];
}
var PILL_CSS = `
.pg-pills{position:absolute;inset:0;pointer-events:none;z-index:3}
.pg-pill{position:absolute;left:var(--x);top:var(--y);transform:translate(-50%,-50%);
pointer-events:auto;font:500 11px/1 var(--pg-mono);letter-spacing:.04em;color:#f4efe1;
text-decoration:none;white-space:nowrap;padding:6px 11px 6px;border-radius:999px;
background:rgba(10,14,24,.62);border:1px solid rgba(244,239,225,.38);
box-shadow:0 1px 0 rgba(0,0,0,.35);opacity:0;transition:opacity .5s ease,background .15s,border-color .15s;
animation:pg-bob 3.6s ease-in-out infinite}
.pg-pill.is-here{opacity:1}
.pg-pill:not(.is-here){pointer-events:none}
.pg-pill:hover{background:rgba(10,14,24,.85);border-color:rgba(244,239,225,.75)}
.pg-pill:focus-visible{outline:2px solid #f4efe1;outline-offset:3px}
@media (max-aspect-ratio:2/3){.pg-pill{left:var(--px);top:var(--py)}}
@keyframes pg-bob{50%{transform:translate(-50%,calc(-50% - 2px))}}
@media (prefers-reduced-motion:reduce){.pg-pill{animation:none;transition:none}}
`.replace(/\n/g, "");

// src/clock.ts
function syncClock(engine) {
  try {
    const start = clockStart(/* @__PURE__ */ new Date(), clockHour(location.search));
    engine.setClock(start.getTime() / 1e3, -start.getTimezoneOffset() * 60);
  } catch {
  }
}

// src/files.ts
var ENGINE = "../dist/";
var thumbPath = (scene) => `${ENGINE}thumbs/${scene}.png`;
var stillPath = (scene, bigStills) => bigStills.has(scene) ? `${scene}-still.png` : thumbPath(scene);

// src/engine.ts
var pending = null;
var ready = null;
var engineFile = (name) => new URL(`${ENGINE}${name}`, document.baseURI).href;
function engineInstalled() {
  return true;
}
function loadEngine() {
  if (pending) return pending;
  pending = (async () => {
    const { loadAmbient } = await import(engineFile("ambient-engine.js"));
    const engine = await loadAmbient(fetch(engineFile("ambient.wasm")));
    syncClock(engine);
    ready = engine;
    return engine;
  })();
  pending.catch(() => {
    pending = null;
  });
  return pending;
}

// src/keys.ts
function keyAction(e) {
  if (e.metaKey || e.ctrlKey || e.altKey || e.shiftKey) return null;
  let action = null;
  switch (e.key) {
    case " ":
    case "Spacebar":
    case "ArrowRight":
      action = "next";
      break;
    case "ArrowLeft":
      action = "previous";
      break;
    case "ArrowUp":
      action = "faster";
      break;
    case "ArrowDown":
      action = "slower";
      break;
    case "Escape":
    case "Esc":
      action = "escape";
      break;
    default:
      switch (e.key.toLowerCase()) {
        case "r":
          action = "restart";
          break;
        case "1":
          action = "normalSpeed";
          break;
        case "f":
          action = "fullscreen";
          break;
        case "g":
          action = "strip";
          break;
      }
  }
  if (e.repeat && action !== "faster" && action !== "slower") return null;
  return action;
}
function stepScene(order, current, step) {
  if (order.length === 0) return current;
  const i = order.indexOf(current);
  const from = i < 0 ? step > 0 ? -1 : 0 : i;
  const n = order.length;
  return order[((from + step) % n + n) % n];
}

// src/dpr.ts
function onDevicePixelRatioChange(fn) {
  let mq = null;
  const arm = () => {
    mq = matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
    mq.addEventListener("change", fire, { once: true });
  };
  const fire = () => {
    fn();
    arm();
  };
  arm();
  return () => mq?.removeEventListener("change", fire);
}

// src/fit.ts
var MIN_SCENE_WIDTH = 240;
var MAX_SCENE_WIDTH = 864;
var MAX_SCENE_HEIGHT = 864;
var finiteOr = (v, fallback) => Number.isFinite(v) && v > 0 ? v : fallback;
function fitScene(input) {
  const dpr = finiteOr(input.devicePixelRatio, 1);
  const minW = input.minWidth ?? MIN_SCENE_WIDTH;
  const maxW = input.maxWidth ?? MAX_SCENE_WIDTH;
  const maxH = input.maxHeight ?? MAX_SCENE_HEIGHT;
  const minSide = Math.max(1, Math.floor(finiteOr(input.minSide ?? 1, 1)));
  const bw = Math.max(1, Math.ceil(finiteOr(input.boxWidth, 1) * dpr - 1e-6));
  const bh = Math.max(1, Math.ceil(finiteOr(input.boxHeight, 1) * dpr - 1e-6));
  const floorK = minSide > 1 ? Math.max(1, Math.floor(Math.min(bw, bh) / minSide)) : Infinity;
  const ideal = Math.max(1, Math.round(finiteOr(input.pixelPoints, 1) * dpr));
  let lo = Math.max(1, Math.ceil(bw / maxW));
  const hi = Math.max(lo, Math.floor(bw / minW));
  lo = Math.min(hi, Math.max(lo, Math.ceil(bh / maxH)));
  const k = Math.min(hi, Math.max(lo, ideal), floorK);
  const width = Math.max(minSide, Math.ceil(bw / k));
  const height = Math.max(minSide, Math.ceil(bh / k));
  return { k, width, height, cssWidth: width * k / dpr, cssHeight: height * k / dpr };
}
var sameFit = (a, b) => !!a && !!b && a.k === b.k && a.width === b.width && a.height === b.height;
function coverScale(fit, boxWidth, boxHeight) {
  const sx = boxWidth / fit.cssWidth;
  const sy = boxHeight / fit.cssHeight;
  const s = Math.max(1, Number.isFinite(sx) ? sx : 1, Number.isFinite(sy) ? sy : 1);
  return Number.isFinite(s) ? s : 1;
}
function toScenePoint(clientX, clientY, rect, sceneWidth, sceneHeight) {
  if (!(rect.width > 0 && rect.height > 0)) return null;
  const u = (clientX - rect.left) / rect.width;
  const v = (clientY - rect.top) / rect.height;
  if (u < 0 || v < 0 || u >= 1 || v >= 1) return null;
  return { x: u * sceneWidth, y: v * sceneHeight };
}

// src/ticker.ts
var Ticker = class {
  last = -1;
  interval;
  tolerance;
  constructor(fps) {
    const f = Number.isFinite(fps) && fps > 0 ? Math.min(fps, 240) : 30;
    this.interval = 1e3 / f;
    this.tolerance = Math.min(4, this.interval / 4);
  }
  reset(nowMs) {
    this.last = nowMs;
  }
  /** The seconds to step by now, or null to wait for a later frame. */
  tick(nowMs) {
    if (this.last < 0) {
      this.last = nowMs;
      return null;
    }
    const elapsed = nowMs - this.last;
    if (elapsed + this.tolerance < this.interval) return null;
    this.last = nowMs;
    return elapsed / 1e3;
  }
};

// src/stage.ts
var stageBox = (b) => b ? { width: b.w, height: b.h, devicePixelRatio: b.dpr } : null;
var sameBox = (a, b) => !!a && !!b && Math.abs(a.w - b.w) < 0.5 && Math.abs(a.h - b.h) < 0.5 && a.dpr === b.dpr;
var CHECK_MS = 500;
var Stage = class {
  canvas;
  show = null;
  fit = null;
  info;
  engine;
  o;
  ctx;
  ticker;
  raf = 0;
  wanted = false;
  onScreen = true;
  destroyed = false;
  live = false;
  scene = "";
  resizeTimer = 0;
  /** the box the show was last fitted to; the box the last check read; the box the page was last told of (onRefit:
   *  first, the box the show was first made at) */
  fittedBox = null;
  checkedBox = null;
  toldBox = null;
  checkTimer = 0;
  io = null;
  ro = null;
  cleanups = [];
  constructor(engine, o) {
    this.engine = engine;
    this.o = o;
    this.info = new Map(engine.scenes.map((s) => [s.name, s]));
    this.ticker = new Ticker(o.fps);
    const c = document.createElement("canvas");
    c.className = "pg-canvas";
    if (o.label) c.setAttribute("role", "img");
    else c.setAttribute("aria-hidden", "true");
    c.style.position = "absolute";
    c.style.left = "0";
    c.style.top = "0";
    c.style.touchAction = o.touch === "own" ? "none" : "pan-y";
    if (o.interactive === false) c.style.pointerEvents = "none";
    if (o.fixed) {
      c.style.width = "100%";
      c.style.height = "100%";
    } else {
      c.style.imageRendering = "pixelated";
      c.style.objectFit = "cover";
      c.style.objectPosition = "0px 0px";
    }
    this.canvas = c;
    this.ctx = c.getContext("2d", { alpha: false });
    o.host.appendChild(c);
    try {
      this.build(o.scene);
    } catch (err) {
      c.remove();
      throw err;
    }
    this.toldBox = this.fittedBox;
    this.listen();
  }
  /** Run (while visible and on screen). */
  play() {
    this.wanted = true;
    this.update();
  }
  /** Stop stepping; the last frame stays. */
  pause() {
    this.wanted = false;
    this.update();
  }
  get playing() {
    return this.raf !== 0;
  }
  /** Ask the page for the box to keep clear again and tell the show (the title has left, say): the scenes
   *  built from now on read it; nothing on screen moves. */
  refreshKeepClear() {
    const show = this.show;
    if (!show || !this.fit || this.destroyed) return;
    show.keepClear = this.o.keepClear?.(this.fit, stageBox(this.fittedBox)) ?? null;
  }
  /** The scene's facts from the engine (drawsPointer, color, seasonal). */
  sceneInfo(name = this.show?.scene ?? this.scene) {
    return this.info.get(name);
  }
  destroy = () => {
    if (this.destroyed) return;
    this.destroyed = true;
    this.update();
    window.clearTimeout(this.resizeTimer);
    this.io?.disconnect();
    this.ro?.disconnect();
    for (const off of this.cleanups) off();
    try {
      this.show?.destroy();
    } catch {
    }
    this.show = null;
    this.canvas.remove();
  };
  // ---------------------------------------------------------------------------
  hostBox() {
    const r = this.o.host.getBoundingClientRect();
    return { w: r.width, h: r.height, dpr: window.devicePixelRatio || 1 };
  }
  measure(box) {
    if (this.o.fixed || !box) {
      const { width, height } = this.o.fixed ?? { width: 1, height: 1 };
      return { k: 1, width, height, cssWidth: width, cssHeight: height };
    }
    return fitScene({
      boxWidth: box.w,
      boxHeight: box.h,
      devicePixelRatio: box.dpr,
      pixelPoints: this.o.pixelPoints,
      minSide: this.engine.minSide
      // never a size the engine refuses
    });
  }
  /** Stretch the picture on screen to cover `box` at once, keeping its shape (./fit.ts coverScale):
   *  whole-pixel sharpness waits for the rebuild, but no strip of the box is left uncovered. */
  cover(box) {
    const fit = this.fit;
    if (!fit || this.o.fixed) return;
    const s = coverScale(fit, box.w, box.h);
    const w = `max(${fit.cssWidth * s}px, 100%)`;
    const h = `max(${fit.cssHeight * s}px, 100%)`;
    if (this.canvas.style.width !== w) this.canvas.style.width = w;
    if (this.canvas.style.height !== h) this.canvas.style.height = h;
  }
  /** Fit the box as it is now: rebuild at its size when the fit changed, else keep the picture
   *  covering it; tell the page of every rebuild, and of a box half a CSS px or more from the box it was last
   *  told of (never the box last fitted: steps under that, each refitted, add up — ladder round 4, J1). */
  refit(box = this.hostBox()) {
    window.clearTimeout(this.resizeTimer);
    this.resizeTimer = 0;
    if (this.destroyed || !this.show || this.o.fixed) return;
    let rebuilt = false;
    if (sameFit(this.fit, this.measure(box))) {
      this.fittedBox = box;
      this.cover(box);
    } else {
      try {
        this.build(this.show.scene ?? this.scene, box);
        rebuilt = true;
      } catch (err) {
        console.warn("playground: the show kept its old size", err);
        this.fittedBox = box;
        this.cover(box);
      }
    }
    if (rebuilt || !sameBox(box, this.toldBox)) {
      this.toldBox = box;
      this.o.onRefit?.();
    }
  }
  /** While it plays, the stage reads its box every CHECK_MS, on a timer of its own (never per frame):
   *  a box that changed with no event about it (from the box last fitted, or from the box last told) is
   *  covered at once and refitted once it has held still between two checks. */
  check = () => {
    this.checkTimer = 0;
    if (!this.raf || this.destroyed || !this.show || this.o.fixed) return;
    const box = this.hostBox();
    if (!sameBox(box, this.fittedBox) || !sameBox(box, this.toldBox)) {
      this.cover(box);
      if (sameBox(box, this.checkedBox)) this.refit(box);
    }
    this.checkedBox = box;
    this.checkTimer = window.setTimeout(this.check, CHECK_MS);
  };
  /** Make (or remake) the show at the box's size and put its first frame up, in one task. A show made in place
   *  of a live one is that show remade (`remake`): the engine decides what carries — the scene, its place in its
   *  year, its hour, the speed, the scenes' clock (VX-1155) — and the page knows nothing of years. */
  build(scene, known) {
    const box = this.o.fixed ? null : known ?? this.hostBox();
    const fit = this.measure(box);
    const old = this.show;
    const keepClear = this.o.keepClear?.(fit, stageBox(box)) ?? null;
    const show = old ? old.remake({ width: fit.width, height: fit.height, keepClear }) : this.engine.createShow({ scene, width: fit.width, height: fit.height, fps: this.o.fps, keepClear });
    show.step(1 / this.o.fps);
    try {
      old?.destroy();
    } catch {
    }
    this.show = show;
    this.fit = fit;
    this.fittedBox = box;
    this.canvas.width = fit.width;
    this.canvas.height = fit.height;
    if (!this.o.fixed) {
      this.canvas.style.width = `max(${fit.cssWidth}px, 100%)`;
      this.canvas.style.height = `max(${fit.cssHeight}px, 100%)`;
    }
    this.ticker.reset(performance.now());
    this.paint();
  }
  paint() {
    const show = this.show;
    if (!show) return;
    this.ctx.putImageData(new ImageData(show.frame, show.width, show.height), 0, 0);
    if (!this.live) {
      this.live = true;
      this.o.host.dataset.live = "";
      this.o.onLive?.();
    }
    const on = show.scene;
    if (on !== null && on !== this.scene) {
      this.scene = on;
      const info = this.info.get(this.scene);
      this.canvas.dataset.cursor = info?.drawsPointer ? "none" : "quiet";
      const label = this.o.label?.(this.scene);
      if (label) this.canvas.setAttribute("aria-label", label);
      this.o.onScene?.(this.scene, info);
    }
    this.o.onFrame?.(show);
  }
  loop = (now) => {
    this.raf = requestAnimationFrame(this.loop);
    const dt = this.ticker.tick(now);
    if (dt === null || !this.show) return;
    try {
      this.show.step(dt);
      this.paint();
    } catch (err) {
      console.warn("playground: the show stopped", err);
      this.wanted = false;
      this.update();
    }
  };
  update() {
    const should = this.wanted && !this.destroyed && !document.hidden && this.onScreen && !!this.show;
    if (should && !this.raf) {
      this.ticker.reset(performance.now());
      syncClock(this.engine);
      this.raf = requestAnimationFrame(this.loop);
      if (!this.o.fixed && !this.checkTimer) this.checkTimer = window.setTimeout(this.check, CHECK_MS);
    } else if (!should && this.raf) {
      cancelAnimationFrame(this.raf);
      this.raf = 0;
      window.clearTimeout(this.checkTimer);
      this.checkTimer = 0;
    }
  }
  on(target, type, fn) {
    target.addEventListener(type, fn);
    this.cleanups.push(() => target.removeEventListener(type, fn));
  }
  point(e) {
    const show = this.show;
    if (!show) return null;
    return toScenePoint(e.clientX, e.clientY, this.canvas.getBoundingClientRect(), show.width, show.height);
  }
  listen() {
    this.on(document, "visibilitychange", () => this.update());
    this.on(document, "astro:before-swap", this.destroy);
    this.io = new IntersectionObserver((entries) => {
      this.onScreen = entries[entries.length - 1].isIntersecting;
      this.update();
    });
    this.io.observe(this.o.host);
    if (!this.o.fixed) {
      const changed = () => {
        if (this.destroyed || !this.show) return;
        this.cover(this.hostBox());
        window.clearTimeout(this.resizeTimer);
        this.resizeTimer = window.setTimeout(() => this.refit(), 200);
      };
      this.ro = new ResizeObserver(changed);
      this.ro.observe(this.o.host);
      this.on(window, "resize", changed);
      this.cleanups.push(onDevicePixelRatioChange(changed));
    }
    if (this.o.interactive === false) return;
    const moved = (e) => {
      const p = this.point(e);
      if (p) this.show?.pointerMoved(p.x, p.y);
    };
    this.on(this.canvas, "pointermove", moved);
    this.on(this.canvas, "pointerdown", (e) => {
      if (e.pointerType !== "mouse") moved(e);
    });
    this.on(this.canvas, "pointerleave", (e) => {
      if (e.pointerType === "mouse") this.show?.pointerLeft();
    });
    this.on(this.canvas, "click", (e) => {
      const p = this.point(e);
      if (p) this.show?.pointerClicked(p.x, p.y);
    });
  }
};

// src/title-pixels.ts
var TITLE_ROMAN = '400 {px}px "Instrument Serif", "Times New Roman", serif';
var TITLE_ITALIC = 'italic 400 {px}px "Instrument Serif", "Times New Roman", serif';
var TITLE_THRESHOLD = 110;
var INK_COLOR = [244, 239, 225];
var INK_MONO = [255, 255, 255];
var DROP = [6, 8, 16, 190];
var fontFor = (face, px) => face.replace("{px}", String(Math.max(1, Math.round(px))));
function titleRuns(title) {
  const words = title.trim().split(/\s+/).filter(Boolean);
  if (words.length === 0) return [];
  if (words.length === 1) return [{ text: words[0], italic: true }];
  return [
    { text: words.slice(0, -1).join(" ") + " ", italic: false },
    { text: words[words.length - 1], italic: true }
  ];
}
var titlePixel = (k) => Math.max(1, Math.round(k * 2 / 3));
function titleNeedsRedraw(drawn, now) {
  if (drawn === null) return false;
  if (drawn.k !== now.k || drawn.mono !== now.mono) return true;
  const a = drawn.on;
  const b = now.on;
  if (!a && !b) return false;
  return !(a && b && a.width === b.width && a.height === b.height && a.devicePixelRatio === b.devicePixelRatio);
}
function titleWidthShare(viewportCssWidth) {
  const w = viewportCssWidth;
  if (!(w > 0)) return 0.5;
  if (w <= 480) return 0.84;
  if (w >= 1e3) return 0.5;
  return 0.84 - (w - 480) / 520 * 0.34;
}
var TITLE_MAX_HEIGHT_SHARE = 0.2;
var TITLE_CENTER_Y = 0.42;
var TITLE_PAD = 2;
function titleAsk(l) {
  const tp = titlePixel(l.k);
  const dpr = l.devicePixelRatio || 1;
  const share = l.widthShare ?? titleWidthShare(l.viewportWidth);
  const wantWidth = Math.max(40, Math.round(share * l.viewportWidth * dpr / tp));
  const maxHeight = Math.max(16, Math.round(TITLE_MAX_HEIGHT_SHARE * l.viewportHeight * dpr / tp));
  return { tp, dpr, wantWidth, maxHeight };
}
function titlePlacement(measure, l) {
  const { tp, dpr, wantWidth, maxHeight } = titleAsk(l);
  const ref = measure(100);
  let px = 100 * wantWidth / ref.width;
  const tall = (ref.ascent + ref.descent) * px / 100;
  if (tall > maxHeight) px = px * maxHeight / tall;
  px = Math.max(8, Math.round(px));
  const m = measure(px);
  const w = Math.ceil(m.width) + TITLE_PAD * 2 + 1;
  const h = Math.ceil(m.ascent + m.descent) + TITLE_PAD * 2 + 1;
  const cssWidth = w * tp / dpr;
  const cssHeight = h * tp / dpr;
  const left = Math.round((l.viewportWidth * dpr - w * tp) / 2) / dpr;
  const top = Math.round(l.viewportHeight * dpr * TITLE_CENTER_Y - h * tp / 2) / dpr;
  return { tp, px, ascent: m.ascent, w, h, left, top, cssWidth, cssHeight };
}
var TITLE_SLACK = 1.07;
function titleBounds(l, subtitle = null) {
  const { tp, dpr, wantWidth, maxHeight } = titleAsk(l);
  const w = Math.ceil(wantWidth * TITLE_SLACK) + TITLE_PAD * 2 + 2;
  const h = Math.ceil(maxHeight * TITLE_SLACK) + TITLE_PAD * 2 + 2;
  const cssWidth = w * tp / dpr;
  const cssHeight = h * tp / dpr;
  const left = (l.viewportWidth - cssWidth) / 2 - 1 / dpr;
  const top = l.viewportHeight * TITLE_CENTER_Y - cssHeight / 2 - 1 / dpr;
  const box = { left, top, width: cssWidth + 2 / dpr, height: cssHeight + 2 / dpr };
  const sub = subtitleOrNone(subtitle);
  if (!sub) return box;
  const half = Math.min(sub.width, l.viewportWidth) / 2 + 1 / dpr;
  const x0 = Math.min(box.left, l.viewportWidth / 2 - half);
  const x1 = Math.max(box.left + box.width, l.viewportWidth / 2 + half);
  return { left: x0, top, width: x1 - x0, height: box.height + sub.gap + sub.height };
}
function stageTitleBox(stage, k) {
  return { k, devicePixelRatio: stage.devicePixelRatio, viewportWidth: stage.width, viewportHeight: stage.height };
}
function stageKeepClear(stage, k, subtitle = null) {
  return cssBoxToScene(titleBounds(stageTitleBox(stage, k), subtitle), k, stage.devicePixelRatio);
}
function subtitleOrNone(s) {
  if (!s) return null;
  const n = (v) => Number.isFinite(v) && v > 0 ? v : 0;
  const line = { gap: n(s.gap), height: n(s.height), width: n(s.width) };
  return line.height > 0 ? line : null;
}
function cssBoxToScene(b, k, devicePixelRatio) {
  const s = (devicePixelRatio || 1) / k;
  return { x: b.left * s, y: b.top * s, width: b.width * s, height: b.height * s };
}
function pixelateTitle(source, width, height, ink, threshold = TITLE_THRESHOLD, drop = DROP) {
  const n = width * height;
  const on = new Uint8Array(n);
  for (let i = 0; i < n; i++) on[i] = source[i * 4 + 3] >= threshold ? 1 : 0;
  const out = new Uint8ClampedArray(n * 4);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const i = y * width + x;
      const o = i * 4;
      if (on[i]) {
        out[o] = ink[0];
        out[o + 1] = ink[1];
        out[o + 2] = ink[2];
        out[o + 3] = 255;
      } else if (x > 0 && y > 0 && on[i - width - 1]) {
        out[o] = drop[0];
        out[o + 1] = drop[1];
        out[o + 2] = drop[2];
        out[o + 3] = drop[3];
      }
    }
  }
  return out;
}
function dissolveMoments(count, seed) {
  let a = seed >>> 0 || 1;
  const rand = () => {
    a = a + 1831565813 >>> 0;
    let t = a;
    t = Math.imul(t ^ t >>> 15, t | 1);
    t ^= t + Math.imul(t ^ t >>> 7, t | 61);
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
  const m = new Float32Array(count);
  for (let i = 0; i < count; i++) m[i] = rand();
  return m;
}
function dissolveInto(base, moments, progress, out) {
  for (let i = 0; i < moments.length; i++) {
    const o = i * 4;
    if (moments[i] < progress) {
      out[o + 3] = 0;
    } else {
      out[o] = base[o];
      out[o + 1] = base[o + 1];
      out[o + 2] = base[o + 2];
      out[o + 3] = base[o + 3];
    }
  }
  return out;
}

// src/stage-title.ts
function stageTitle(o) {
  const stageSize = () => {
    const r = o.host.getBoundingClientRect();
    return { width: r.width, height: r.height, devicePixelRatio: window.devicePixelRatio || 1 };
  };
  const titleK = (box) => o.fit()?.k ?? fitScene({ boxWidth: box.width, boxHeight: box.height, devicePixelRatio: box.devicePixelRatio, pixelPoints: o.pixelPoints }).k;
  return {
    /** What the title would be drawn for now: the scene's pixel, the ink, the stage's box and the pixel ratio. */
    now: () => {
      const box = stageSize();
      return { k: titleK(box), mono: o.mono(), on: box };
    },
    /** The title's layout for `now` (what ./title.ts draws): the sizing rule's inputs on the stage's box, its ink. */
    layout: (now) => ({ ...stageTitleBox(now.on, now.k), mono: now.mono }),
    /** The box the title may occupy (and its subtitle's line, when there is one), in the scene pixels of a show
     *  at `fit` (the largest the sizing rule lets it be: no font needed, so it is right from the first frame);
     *  null once it has left. Laid out on `box`, the stage's box the show is fitted to (the Stage hands it), which is
     *  the box the title is laid out on too (./title-pixels.ts stageKeepClear; ladder round 3, R-RV-6): so it is
     *  where the title is for as long as the show stands, whether a phone's browser bar comes or goes. At the pixel
     *  ratio `box` carries, the one the show was fitted at, never a fresh read of the window's (ladder round 4, J4). */
    keepClear: (fit, box) => o.up() ? stageKeepClear(box ?? stageSize(), fit.k, o.subtitle()) : null
  };
}

// src/title.ts
var LEAVE_MS = 900;
var PixelTitle = class {
  canvas;
  runs;
  base = null;
  gone = false;
  leaving = 0;
  constructor(canvas, title) {
    this.canvas = canvas;
    this.runs = titleRuns(title);
  }
  /** The faces are loaded (or three seconds have passed: then the fallback serif). */
  ready() {
    if (!document.fonts?.load) return Promise.resolve();
    const faces = [fontFor(TITLE_ROMAN, 40), fontFor(TITLE_ITALIC, 40)];
    const load = Promise.all(faces.map((f) => document.fonts.load(f))).then(() => void 0);
    const late = new Promise((r) => setTimeout(r, 3e3));
    return Promise.race([load, late]).catch(() => void 0);
  }
  draw(l) {
    if (this.gone || this.runs.length === 0) return;
    const scratch = document.createElement("canvas");
    const sc = scratch.getContext("2d", { willReadFrequently: true });
    const measure = (px2) => {
      let width = 0;
      let ascent = 0;
      let descent = 0;
      let right = 0;
      for (const run of this.runs) {
        sc.font = fontFor(run.italic ? TITLE_ITALIC : TITLE_ROMAN, px2);
        const m = sc.measureText(run.text);
        right = width + Math.max(m.width, m.actualBoundingBoxRight || 0);
        width += m.width;
        ascent = Math.max(ascent, m.actualBoundingBoxAscent || px2 * 0.8);
        descent = Math.max(descent, m.actualBoundingBoxDescent || px2 * 0.25);
      }
      return { width: Math.max(width, right), ascent, descent };
    };
    const p = titlePlacement(measure, l);
    const { px, w, h } = p;
    scratch.width = w;
    scratch.height = h;
    sc.fillStyle = "#fff";
    sc.textBaseline = "alphabetic";
    let x = TITLE_PAD;
    for (const run of this.runs) {
      sc.font = fontFor(run.italic ? TITLE_ITALIC : TITLE_ROMAN, px);
      sc.fillText(run.text, x, TITLE_PAD + Math.ceil(p.ascent));
      x += sc.measureText(run.text).width;
    }
    const source = sc.getImageData(0, 0, w, h).data;
    this.base = pixelateTitle(source, w, h, l.mono ? INK_MONO : INK_COLOR, TITLE_THRESHOLD);
    const c = this.canvas;
    c.width = w;
    c.height = h;
    c.style.width = `${p.cssWidth}px`;
    c.style.height = `${p.cssHeight}px`;
    c.style.left = `${p.left}px`;
    c.style.top = `${p.top}px`;
    c.parentElement?.style.setProperty("--pg-title-bottom", `${p.top + p.cssHeight}px`);
    c.getContext("2d").putImageData(new ImageData(this.base, w, h), 0, 0);
    c.dataset.drawn = "";
  }
  /** Leave with a random pixel dissolve; `instant` under reduced motion. */
  leave(instant) {
    if (this.gone) return Promise.resolve();
    this.gone = true;
    const c = this.canvas;
    const base = this.base;
    if (instant || !base) {
      c.hidden = true;
      return Promise.resolve();
    }
    const ctx = c.getContext("2d");
    const moments = dissolveMoments(base.length / 4, Math.random() * 2 ** 31 | 0);
    const out = new Uint8ClampedArray(base.length);
    const start = performance.now();
    return new Promise((resolve) => {
      const frame = (now) => {
        const p = (now - start) / LEAVE_MS;
        ctx.putImageData(new ImageData(dissolveInto(base, moments, p, out), c.width, c.height), 0, 0);
        if (p < 1.05 && !document.hidden) {
          this.leaving = requestAnimationFrame(frame);
        } else {
          c.hidden = true;
          resolve();
        }
      };
      this.leaving = requestAnimationFrame(frame);
    });
  }
  get isGone() {
    return this.gone;
  }
  cancel() {
    cancelAnimationFrame(this.leaving);
  }
};

// src/year.ts
var SEASON_LEAD = 0.06;
function seasonPoints(v) {
  if (!Array.isArray(v) || v.length !== 4) return null;
  if (!v.every((p) => typeof p === "number" && Number.isFinite(p) && p >= 0 && p < 1)) return null;
  for (let i = 1; i < 4; i++) if (!(v[i] > v[i - 1])) return null;
  return v;
}
var seasonIndex = (season) => (Math.round(season) % 4 + 4) % 4;
function seasonOf(phase) {
  const p = phase - Math.floor(phase);
  return Math.min(3, Math.floor(p * 4));
}
function seasonTarget(season, points) {
  const s = seasonIndex(season);
  return seasonPoints(points)?.[s] ?? s / 4 + SEASON_LEAD;
}
function seasonAt(phase, points) {
  const P = seasonPoints(points);
  if (!P) return seasonOf(phase);
  const p = phase - Math.floor(phase);
  let s = 3;
  for (let i = 0; i < 4; i++) if (p >= P[i]) s = i;
  return s;
}
function seasonPress(phase, season, points) {
  if (phase === null || !Number.isFinite(phase)) return null;
  if (seasonAt(phase, points) === seasonIndex(season)) return null;
  return seasonTarget(season, points);
}
var SPEED_STEPS = [0.5, 1, 2, 4, 8, 16, 32];
var clampSpeed = (s) => Number.isFinite(s) ? Math.min(SPEED_STEPS[SPEED_STEPS.length - 1], Math.max(SPEED_STEPS[0], s)) : 1;
function speedUp(speed) {
  const s = clampSpeed(speed);
  return SPEED_STEPS.find((x) => x > s) ?? s;
}
function speedDown(speed) {
  const s = clampSpeed(speed);
  return [...SPEED_STEPS].reverse().find((x) => x < s) ?? s;
}
function speedLabel(speed) {
  const s = clampSpeed(speed);
  return `${s === 0.5 ? "½" : String(s)}×`;
}

// src/page.ts
var D = playground_default;
var IDLE_MS = 3200;
function initPlayground() {
  const root = document.querySelector("[data-pg-stage]");
  if (!root || "pgInit" in root.dataset) return;
  root.dataset.pgInit = "";
  const $ = (sel) => document.querySelector(sel);
  const $$ = (sel) => [...document.querySelectorAll(sel)];
  const body = document.body;
  const still = $("[data-pg-still]");
  const nameBtn = $("[data-pg-name]");
  const nameText = $("[data-pg-scene-title]");
  const speedTag = $("[data-pg-speed]");
  const seasons = $("[data-pg-seasons]");
  const seasonBtns = $$("[data-pg-season]");
  const strip = $("[data-pg-strip]");
  const stripItems = $$("[data-pg-goto]");
  const corner = $("[data-pg-corner]");
  const playBtn = $("[data-pg-play]");
  const subtitle = $("[data-pg-subtitle]");
  const pills = $$("[data-pill-scene]");
  const titleCanvas = $("[data-pg-title]");
  const titles = JSON.parse(root.dataset.titles ?? "{}");
  const monoAtBuild = new Set(JSON.parse(root.dataset.mono ?? "[]"));
  const bigStills = new Set(JSON.parse(root.dataset.stills ?? "[]"));
  const stillOf = (s) => stillPath(s, bigStills);
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const saveData = navigator.connection?.saveData === true;
  const autoplay = !reduce && !saveData;
  let stage = null;
  let catalog = /* @__PURE__ */ new Map();
  const seasonsOf = (name) => name ? catalog.get(name)?.seasons : void 0;
  let scene = startScene(location.hash, D);
  const arrivedOn = scene;
  let starting = false;
  const keepTitle = titleStays(location.search);
  let titleInk = arrivedOn;
  const title = new PixelTitle(titleCanvas, D.title);
  const isMono = (name) => {
    const info = stage?.sceneInfo(name);
    return info ? !info.color : monoAtBuild.has(name);
  };
  const onStage = stageTitle({
    host: root,
    pixelPoints: D.pixelPoints,
    fit: () => stage?.fit ?? null,
    mono: () => isMono(titleInk),
    up: () => titleUp,
    subtitle: () => subtitleLine()
  });
  let titleDrawnFor = null;
  const drawTitle = () => {
    const now = onStage.now();
    const on = now.on;
    if (!(on.width > 0 && on.height > 0)) return;
    title.draw(onStage.layout(now));
    titleDrawnFor = now;
  };
  title.ready().then(drawTitle);
  let titleTimer = 0;
  const redrawTitle = () => {
    clearTimeout(titleTimer);
    titleTimer = window.setTimeout(() => {
      if (!stage && titleNeedsRedraw(titleDrawnFor, onStage.now())) drawTitle();
    }, 250);
  };
  window.addEventListener("resize", redrawTitle);
  new ResizeObserver(redrawTitle).observe(root);
  onDevicePixelRatioChange(redrawTitle);
  const titleWears = (name) => {
    if (name === titleInk) return;
    titleInk = name;
    if (titleNeedsRedraw(titleDrawnFor, onStage.now())) drawTitle();
  };
  let titleUp = D.title.trim().length > 0;
  const subtitleLine = () => {
    if (!subtitle || !subtitle.textContent?.trim()) return null;
    const words = document.createRange();
    words.selectNodeContents(subtitle);
    return {
      gap: parseFloat(getComputedStyle(subtitle).marginTop) || 0,
      height: subtitle.getBoundingClientRect().height,
      width: words.getBoundingClientRect().width
    };
  };
  const titleLetsGo = () => {
    if (!titleUp) return;
    titleUp = false;
    stage?.refreshKeepClear();
  };
  const titleLeaves = () => {
    titleLetsGo();
    if (title.isGone) return;
    title.leave(reduce);
    subtitle?.classList.add("is-gone");
    corner.classList.add("has-name");
  };
  const current = () => stage?.show?.scene ?? scene;
  let shown = "";
  const showScene = (name) => {
    if (name === shown) return;
    shown = scene = name;
    nameText.textContent = titles[name] ?? name;
    nameBtn.setAttribute("aria-label", `${titles[name] ?? name} — all scenes`);
    for (const b of stripItems) b.setAttribute("aria-current", String(b.dataset.pgGoto === name));
    if (location.hash.slice(1) !== name) history.replaceState(history.state, "", `#${name}`);
    if (!keepTitle && name !== arrivedOn) titleLeaves();
    if (!stage) {
      still.src = stillOf(name);
      placePills(name);
      if (keepTitle) titleWears(name);
    }
  };
  const go = (name) => {
    if (!D.scenes.includes(name)) return false;
    const wasUp = titleUp;
    if (!keepTitle && name !== arrivedOn) titleLetsGo();
    if (stage?.show) {
      try {
        stage.show.go(name);
      } catch (err) {
        console.warn(`playground: no scene "${name}" in this engine`, err);
        if (wasUp && !titleUp) {
          titleUp = true;
          stage.refreshKeepClear();
        }
        return false;
      }
    }
    showScene(name);
    return true;
  };
  const step = (by) => {
    if (stage?.show?.dissolving) return;
    for (let i = 1; i < D.scenes.length; i++) if (go(stepScene(D.scenes, current(), by * i))) return;
  };
  let pillsFor = null;
  let seasonal = null;
  let lit = -1;
  let pressed = -1;
  let speedShown = 1;
  const placePills = (here) => {
    if (here === pillsFor) return;
    pillsFor = here;
    for (const p of pills) {
      const on = p.dataset.pillScene === here;
      if (on) p.hidden = false;
      p.classList.toggle("is-here", on);
      if (on) {
        p.removeAttribute("tabindex");
        p.removeAttribute("aria-hidden");
      } else {
        p.setAttribute("tabindex", "-1");
        p.setAttribute("aria-hidden", "true");
      }
    }
  };
  const sync = (show) => {
    placePills(show.dissolving ? "" : show.scene ?? "");
    if (keepTitle && !show.dissolving && show.scene) titleWears(show.scene);
    const yp = show.yearPhase();
    const hasYear = yp !== null;
    if (hasYear !== seasonal) {
      seasonal = hasYear;
      seasons.hidden = !hasYear;
      lit = -1;
    }
    if (yp !== null) {
      const s = seasonAt(yp, seasonsOf(show.scene));
      if (s !== lit) {
        lit = s;
        seasonBtns.forEach((b, i) => b.setAttribute("aria-pressed", String(i === s)));
      }
    }
    if (pressed >= 0 && !show.seeking) {
      seasonBtns[pressed]?.classList.remove("is-seeking");
      pressed = -1;
    }
    if (show.speed !== speedShown) {
      speedShown = show.speed;
      speedTag.textContent = speedLabel(show.speed);
      speedTag.hidden = show.speed === 1;
    }
  };
  let retryTimer = 0;
  const retryOnResize = () => {
    clearTimeout(retryTimer);
    retryTimer = window.setTimeout(() => {
      if (!stage) start();
    }, 250);
  };
  const start = async () => {
    if (stage || starting || !engineInstalled()) return;
    starting = true;
    try {
      const engine = await loadEngine();
      catalog = new Map(engine.scenes.map((s) => [s.name, s]));
      stage = new Stage(engine, {
        host: root,
        scene: current(),
        fps: D.fps,
        pixelPoints: D.pixelPoints,
        touch: "own",
        label: (s) => titles[s] ?? s,
        onScene: (s, _info) => showScene(s),
        onFrame: sync,
        // the title follows the stage's own signal: it has remade the show, or its box has moved half a CSS
        // px from the box it last told of, after a resize or when it noticed by itself (VX-1100: in her
        // Firefox the title, too, stayed at an older window's size); the show is then handed the title's
        // box on that box, so a scene built later in it keeps the title's box as it now is (ladder round 4, J1)
        onRefit: () => {
          drawTitle();
          stage?.refreshKeepClear();
        },
        // the title's box, for each show the stage makes (the first, and each one remade at a new size)
        keepClear: onStage.keepClear
      });
      stage.play();
      playBtn.hidden = true;
      window.removeEventListener("resize", retryOnResize);
      if (titleNeedsRedraw(titleDrawnFor, onStage.now())) drawTitle();
    } catch (err) {
      console.warn("playground: no engine — the stills stay", err);
      playBtn.hidden = autoplay;
      if (err instanceof RangeError) window.addEventListener("resize", retryOnResize);
    } finally {
      starting = false;
    }
  };
  showScene(scene);
  still.src = stillOf(scene);
  if (autoplay) start();
  else if (engineInstalled()) playBtn.hidden = false;
  playBtn.addEventListener("click", () => start());
  $("[data-pg-prev]").addEventListener("click", () => step(-1));
  $("[data-pg-next]").addEventListener("click", () => step(1));
  seasonBtns.forEach(
    (b, i) => b.addEventListener("click", () => {
      const show = stage?.show;
      if (!show) return;
      const target = seasonPress(show.yearPhase(), i, seasonsOf(show.scene));
      if (target === null) return;
      show.seekYear(target);
      if (pressed >= 0) seasonBtns[pressed].classList.remove("is-seeking");
      pressed = i;
      b.classList.add("is-seeking");
    })
  );
  const stripOpen = () => !strip.hidden;
  const openStrip = () => {
    strip.hidden = false;
    nameBtn.setAttribute("aria-expanded", "true");
    (stripItems.find((b) => b.dataset.pgGoto === current()) ?? stripItems[0])?.focus();
    wake();
  };
  const closeStrip = () => {
    if (strip.hidden) return;
    const hadFocus = strip.contains(document.activeElement);
    strip.hidden = true;
    nameBtn.setAttribute("aria-expanded", "false");
    if (hadFocus) nameBtn.focus();
  };
  nameBtn.addEventListener("click", () => stripOpen() ? closeStrip() : openStrip());
  for (const b of stripItems) {
    b.addEventListener("click", () => {
      go(b.dataset.pgGoto);
      closeStrip();
    });
  }
  root.addEventListener("pointerdown", () => closeStrip());
  window.addEventListener("hashchange", () => {
    const want = startScene(location.hash, D);
    if (want !== current()) go(want);
  });
  document.addEventListener("keydown", (e) => {
    const action = keyAction(e);
    if (!action) return;
    const target = e.target;
    if (e.key === " " && target?.closest("[data-pg-strip], a")) return;
    if (stripOpen() && action !== "escape" && action !== "strip") {
      if (action === "next" || action === "previous") {
        e.preventDefault();
        const i = stripItems.indexOf(document.activeElement);
        const n = stripItems.length;
        stripItems[((i < 0 ? 0 : i + (action === "next" ? 1 : -1)) % n + n) % n]?.focus();
      }
      return;
    }
    const show = stage?.show;
    switch (action) {
      case "next":
        step(1);
        break;
      case "previous":
        step(-1);
        break;
      case "restart":
        show?.restart();
        break;
      case "faster":
        if (show) show.speed = speedUp(show.speed);
        break;
      case "slower":
        if (show) show.speed = speedDown(show.speed);
        break;
      case "normalSpeed":
        if (show) show.speed = 1;
        break;
      case "fullscreen":
        if (document.fullscreenElement) document.exitFullscreen?.().catch(() => {
        });
        else document.documentElement.requestFullscreen?.().catch(() => {
        });
        break;
      case "strip":
        stripOpen() ? closeStrip() : openStrip();
        break;
      case "escape":
        if (stripOpen()) closeStrip();
        else return;
        break;
    }
    e.preventDefault();
    if (action === "faster" || action === "slower" || action === "normalSpeed") {
      if (show) sync(show);
    }
  });
  let idleTimer = 0;
  let overChrome = false;
  const chrome = $$("[data-chrome]");
  for (const el of chrome) {
    el.addEventListener("pointerenter", () => overChrome = true);
    el.addEventListener("pointerleave", () => overChrome = false);
  }
  const sleep = () => {
    const focused = document.activeElement;
    const focusInChrome = !!focused?.matches(":focus-visible") && (chrome.some((el) => el.contains(focused)) || strip.contains(focused));
    if (stripOpen() || overChrome || focusInChrome || !playBtn.hidden) return wake();
    body.classList.add("pg-idle");
  };
  function wake() {
    body.classList.remove("pg-idle");
    clearTimeout(idleTimer);
    if (!reduce) idleTimer = window.setTimeout(sleep, IDLE_MS);
  }
  for (const type of ["pointermove", "pointerdown", "keydown", "focusin"]) {
    document.addEventListener(type, wake, { passive: true });
  }
  wake();
}

// src/main.ts
initPlayground();
