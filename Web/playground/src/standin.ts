// A STAND-IN for the engine — never the real thing, never shipped.
//
// It keeps the engine contract (./engine-types.ts, the engine's own .d.ts) with
// a cheap picture: a tinted field per scene, a few drifting blobs, ripples where
// you click, a ring where the pointer is (on the scenes it says draw their own
// pointer), a pixel dissolve between scenes, and a year on the seasonal scenes
// that seekYear turns. And it refuses what the engine refuses: a side under
// MIN_SIDE or over MAX_SIDE (a RangeError), a scene it does not carry (an Error,
// from createShow and from go). Used by the tests (scripts/playground.test.mjs)
// and, on the dev server only, with ?standin in the address (./engine.ts) to
// work on the page without the WebAssembly module. The real engine is
// Ambient's own scene code.
//
// Its scenes are the ones it is given — the page's own list
// (src/data/playground.json's `scenes`), so adding a scene stays one line there
// plus its thumbnail. Their facts are more than its picture's colour: whether a
// scene has a year, is in colour and paints its own pointer decide the page's
// season glyphs, its pure white title and its cursor. So they are the engine's
// own, from its catalog (src/data/ambient-scenes.json, which `npm run
// playground-engine` copies in; the caller passes it). The hand sets below
// stand in only when there is no catalog yet, and for a scene it lacks (the
// data test refuses that).

import type { AmbientEngine, AmbientShow, KeepClear, RemakeOptions, SceneInfo, ShowOptions } from './engine-types.ts';

/** The engine's bounds for a show's side, in scene pixels (Ambient's WebShow.minimumSide … maximumSide). */
export const MIN_SIDE = 64;
export const MAX_SIDE = 4096;

const SEASONAL = new Set(['tea-garden', 'valley', 'city', 'high-country', 'bonsai']);
const MONO = new Set(['koi-ripple', 'night-sky', 'rain', 'sand-garden']);
const WATER = new Set(['koi-color', 'koi-ripple', 'jellyfish', 'reef']);

const title = (n: string) => n.replace(/-/g, ' ').replace(/^./, (c) => c.toUpperCase());

/** A scene's facts from the hand sets: only without the engine's catalog. */
export function standInInfo(name: string): SceneInfo {
  return {
    name,
    title: `${title(name)} (stand-in)`,
    group: SEASONAL.has(name) ? 'seasons' : WATER.has(name) ? 'water' : MONO.has(name) ? 'blackAndWhite' : 'places',
    color: !MONO.has(name),
    seasonal: SEASONAL.has(name),
    drawsPointer: WATER.has(name),
  };
}

type Facts = (name: string) => SceneInfo;

/** A scene's facts: the engine's own where its catalog has the scene, else the hand sets'. */
function factsFrom(catalog: readonly SceneInfo[] | null | undefined): Facts {
  const byName = new Map((catalog ?? []).map((s) => [s.name, s]));
  return (name) => {
    const real = byName.get(name);
    return real ? { ...real, title: `${real.title} (stand-in)` } : standInInfo(name);
  };
}

function hash(s: string) {
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619);
  return h >>> 0;
}

function rng(seed: number) {
  let a = seed >>> 0 || 1;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), a | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

interface Blob { x: number; y: number; vx: number; vy: number; r: number }

/** A box to keep clear as the engine takes one: null, or numbers with some area (anything else: null),
 *  frozen. The stand-in's picture keeps nothing clear; it keeps the box, as the contract says. */
export function keepClearBox(b: unknown): KeepClear | null {
  if (b === undefined || b === null || typeof b !== 'object') return null;
  const o = b as Record<string, unknown>;
  const x = Number(o.x), y = Number(o.y), width = Number(o.width), height = Number(o.height);
  if (![x, y, width, height].every(Number.isFinite) || !(width > 0 && height > 0)) return null;
  return Object.freeze({ x, y, width, height });
}

class StandInShow implements AmbientShow {
  readonly width: number;
  readonly height: number;
  private rate = 1;
  private buf: Uint8ClampedArray;
  private prev: Uint8ClampedArray;
  private current: string;
  private target: string | null = null;
  private dissolve = 0;
  private readonly dissolveSeconds: number;
  private blobs: Blob[] = [];
  private ripples: { x: number; y: number; age: number }[] = [];
  private pointer: { x: number; y: number } | null = null;
  private pointerRest = 0;
  private year = 0;
  private seekTo: number | null = null;
  private seekLeft = 0;
  private time = 0;
  private dead = false;
  private random: () => number;
  private readonly known: (name: string) => boolean;
  private readonly facts: Facts;
  private readonly freed: () => void;
  /** The engine's createShow (its refusals included): a remade show is made by it. */
  private readonly make: (o: ShowOptions) => StandInShow;
  private box: KeepClear | null;

  constructor(o: ShowOptions, known: (name: string) => boolean, facts: Facts, freed: () => void,
    make: (o: ShowOptions) => StandInShow) {
    this.box = keepClearBox(o.keepClear);
    this.known = known;
    this.facts = facts;
    this.freed = freed;
    this.make = make;
    this.width = Math.floor(o.width);
    this.height = Math.floor(o.height);
    this.buf = new Uint8ClampedArray(this.width * this.height * 4);
    this.prev = new Uint8ClampedArray(this.buf.length);
    this.current = o.scene;
    this.dissolveSeconds = o.dissolveSeconds ?? 1.2;
    this.random = rng(Number(o.seed ?? Math.floor(Math.random() * 2 ** 31)));
    this.begin();
    this.paint();
  }

  get frame() {
    return this.buf;
  }
  get scene() {
    return this.dead ? null : (this.target ?? this.current);
  }
  get dissolving() {
    return !this.dead && this.target !== null;
  }
  get seeking() {
    return !this.dead && this.seekTo !== null;
  }
  get destroyed() {
    return this.dead;
  }
  /** The box the scenes keep clear of as they are built (the engine's contract); the stand-in only keeps it. */
  get keepClear() {
    return this.box;
  }
  set keepClear(b: KeepClear | null) {
    this.box = keepClearBox(b);
  }
  /** Ambient's ¼ … 32, clamped. */
  get speed() {
    return this.rate;
  }
  set speed(v: number) {
    if (Number.isFinite(v)) this.rate = Math.min(32, Math.max(0.25, v));
  }

  private begin() {
    this.blobs = Array.from({ length: 6 }, () => ({
      x: this.random() * this.width,
      y: this.random() * this.height,
      vx: (this.random() - 0.5) * 18,
      vy: (this.random() - 0.5) * 12,
      r: 6 + this.random() * Math.min(this.width, this.height) * 0.08,
    }));
    this.ripples = [];
    this.year = this.random();
  }

  step(dt: number) {
    if (this.dead) return;
    const real = Math.min(Math.max(dt, 0), 0.25);
    const sim = real * this.speed;
    this.time += sim;
    if (this.pointer) {
      this.pointerRest += real;
      if (this.pointerRest > 4) this.pointerLeft();
    }
    if (this.facts(this.current).seasonal) this.year = (this.year + sim / 120) % 1;
    for (const b of this.blobs) {
      b.x = (b.x + b.vx * sim + this.width) % this.width;
      b.y = (b.y + b.vy * sim + this.height) % this.height;
    }
    for (const r of this.ripples) r.age += sim;
    this.ripples = this.ripples.filter((r) => r.age < 2.5);
    if (this.seekTo !== null) {
      this.seekLeft -= real;
      if (this.seekLeft <= 0) {
        this.prev.set(this.buf);
        this.year = this.seekTo;
        this.seekTo = null;
        this.target = this.current;
        this.dissolve = 0;
      }
    }
    if (this.target !== null) {
      if (this.dissolve === 0 && this.target !== this.current) {
        this.current = this.target;
        this.begin();
      }
      this.dissolve += real / this.dissolveSeconds;
      if (this.dissolve >= 1) {
        this.target = null;
        this.dissolve = 0;
      }
    }
    this.paint();
  }

  private paint() {
    const { width: w, height: h, buf } = this;
    const info = this.facts(this.current);
    const hue = hash(this.current) % 360;
    const season = info.seasonal ? Math.floor(this.year * 4) % 4 : -1;
    const tint = [[255, 200, 220], [255, 240, 160], [230, 140, 60], [220, 235, 255]][season] ?? [255, 255, 255];
    const base = hsl(hue, 0.45, 0.22);
    const top = hsl((hue + 40) % 360, 0.5, 0.12);
    const reveal = this.target !== null ? this.dissolve : 1;
    const reveals = this.target !== null ? rng(7) : null;
    for (let y = 0; y < h; y++) {
      const v = y / h;
      for (let x = 0; x < w; x++) {
        const o = (y * w + x) * 4;
        if (reveals && reveals() > reveal) {
          buf[o] = this.prev[o];
          buf[o + 1] = this.prev[o + 1];
          buf[o + 2] = this.prev[o + 2];
          buf[o + 3] = 255;
          continue;
        }
        let r = top[0] + (base[0] - top[0]) * v;
        let g = top[1] + (base[1] - top[1]) * v;
        let b = top[2] + (base[2] - top[2]) * v;
        // a slow dither of stripes, so motion reads
        if ((x + y + Math.floor(this.time * 6)) % 23 === 0) { r += 18; g += 18; b += 18; }
        if (season >= 0) { r = r * 0.7 + tint[0] * 0.08; g = g * 0.7 + tint[1] * 0.08; b = b * 0.7 + tint[2] * 0.08; }
        if (!info.color) { const l = (r + g + b) / 3; r = g = b = l > 40 ? 255 : 0; }
        buf[o] = r; buf[o + 1] = g; buf[o + 2] = b; buf[o + 3] = 255;
      }
    }
    const ink = info.color ? hsl((hue + 180) % 360, 0.6, 0.65) : [255, 255, 255];
    for (const bl of this.blobs) disc(buf, w, h, bl.x, bl.y, bl.r, ink);
    for (const rp of this.ripples) ring(buf, w, h, rp.x, rp.y, 2 + rp.age * 22, [255, 255, 255]);
    if (this.pointer && info.drawsPointer) ring(buf, w, h, this.pointer.x, this.pointer.y, 3, [255, 255, 255]);
    if (this.target === null) this.prev.set(buf);
  }

  go(scene: string) {
    if (!this.known(scene)) throw new Error(`stand-in: no scene "${scene}"`);
    if (this.dead) return;
    this.seekTo = null; // a seek in progress is dropped, as the engine drops it
    this.prev.set(this.buf);
    this.target = scene;
    this.dissolve = 0;
  }
  restart() {
    if (this.dead || this.target !== null) return; // ignored mid-dissolve, as on the Mac
    this.go(this.current);
    this.begin();
  }
  pointerMoved(x: number, y: number) {
    this.pointer = { x, y };
    this.pointerRest = 0;
  }
  pointerLeft() {
    this.pointer = null;
  }
  pointerClicked(x: number, y: number) {
    this.ripples.push({ x, y, age: 0 });
  }
  /** The contract's: while a turn runs, the phase it is turning to. */
  yearPhase() {
    if (!this.facts(this.current).seasonal) return null;
    return this.seekTo ?? this.year;
  }
  /** The contract's remake: a NEW show of the scene on screen (the one dissolving in, while one does) at another
   *  size, carrying what the stand-in keeps of what the engine carries — its year as `yearPhase()` reads it, its
   *  speed and its time — with nothing turning or dissolving; this show untouched. */
  remake(o: RemakeOptions): AmbientShow {
    if (this.dead) throw new Error('stand-in: a destroyed show cannot be remade');
    const show = this.make({ scene: this.target ?? this.current, width: o.width, height: o.height, seed: o.seed,
      keepClear: o.keepClear, dissolveSeconds: this.dissolveSeconds });
    show.rate = this.rate;
    show.time = this.time;
    const year = this.yearPhase();
    if (year !== null) show.year = year;
    return show;
  }
  seekYear(phase: number) {
    if (!this.facts(this.current).seasonal) return;
    this.seekTo = ((phase % 1) + 1) % 1;
    this.seekLeft = 0.8;
  }
  destroy() {
    if (this.dead) return;
    this.dead = true;
    this.buf = new Uint8ClampedArray(0);
    this.freed();
  }
}

function hsl(h: number, s: number, l: number): [number, number, number] {
  const a = s * Math.min(l, 1 - l);
  const f = (n: number) => {
    const k = (n + h / 30) % 12;
    return 255 * (l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)));
  };
  return [f(0), f(8), f(4)];
}

function disc(buf: Uint8ClampedArray, w: number, h: number, cx: number, cy: number, r: number, c: number[]) {
  for (let y = Math.max(0, Math.floor(cy - r)); y <= Math.min(h - 1, cy + r); y++) {
    for (let x = Math.max(0, Math.floor(cx - r)); x <= Math.min(w - 1, cx + r); x++) {
      if ((x - cx) ** 2 + (y - cy) ** 2 <= r * r) {
        const o = (y * w + x) * 4;
        buf[o] = c[0]; buf[o + 1] = c[1]; buf[o + 2] = c[2];
      }
    }
  }
}

function ring(buf: Uint8ClampedArray, w: number, h: number, cx: number, cy: number, r: number, c: number[]) {
  const n = Math.max(12, Math.ceil(r * 6));
  for (let i = 0; i < n; i++) {
    const x = Math.round(cx + Math.cos((i / n) * Math.PI * 2) * r);
    const y = Math.round(cy + Math.sin((i / n) * Math.PI * 2) * r);
    if (x < 0 || y < 0 || x >= w || y >= h) continue;
    const o = (y * w + x) * 4;
    buf[o] = c[0]; buf[o + 1] = c[1]; buf[o + 2] = c[2];
  }
}

/** A stand-in engine carrying exactly `names` (pass the page's own list), with the
 *  scenes' facts from `catalog`, the engine's own (src/data/ambient-scenes.json). */
export function createStandInEngine(names: readonly string[], catalog?: readonly SceneInfo[] | null): AmbientEngine {
  const carried = new Set(names);
  const known = (name: string) => carried.has(name);
  const facts = factsFrom(catalog);
  let live = 0;
  const make = (o: ShowOptions): StandInShow => {
    if (!known(o?.scene)) throw new Error(`stand-in: no scene "${o?.scene}" (scenes: ${names.join(', ')})`);
    const width = Math.floor(o.width);
    const height = Math.floor(o.height);
    if (!(width >= MIN_SIDE && height >= MIN_SIDE && width <= MAX_SIDE && height <= MAX_SIDE)) {
      throw new RangeError(`stand-in: a show is ${MIN_SIDE} to ${MAX_SIDE} scene pixels each way (asked ${o.width} × ${o.height})`);
    }
    const show = new StandInShow(o, known, facts, () => live--, make);
    live++;
    return show;
  };
  return {
    scenes: names.map(facts),
    minSide: MIN_SIDE,
    maxSide: MAX_SIDE,
    setClock() {},
    createShow: make,
    get liveShows() {
      return live;
    },
    get memoryBytes() {
      return 0;
    },
    seekBudgetMs: 6,
  };
}
