// The stage: one live show in one box. Shared by home (the pond, a hovered
// preview) and /playground (the whole viewport).
//
// - The canvas is the scene's own size, shown at whole device pixels per scene
//   pixel, never smoothed (./fit.ts), and covers its box; the box hides the
//   overhang, and never asks for a side under the engine's own minimum
//   (engine.minSide). A preview instead shows a fixed scene size (288 × 187, the
//   thumbnails' size) at the tile's size, smoothed like the thumbnail it
//   replaces.
// - The loop is requestAnimationFrame stepping the show at `fps` with real
//   elapsed time (./ticker.ts) and painting its frame with putImageData. It runs
//   only while it is wanted, the tab is visible and the box is on screen
//   (IntersectionObserver); a ClientRouter swap (astro:before-swap) destroys it.
// - Resizing the box (debounced) rebuilds the show at the new size: the live
//   show remade (`remake`, VX-1155), so the same scene at its place in its year
//   and its hour, at the same speed, swapping in one task so nothing flashes and
//   no picture of another season shows. Until then the old
//   picture is stretched to cover the box at once (./fit.ts coverScale), so no
//   strip of the box is ever left showing what is under the canvas. And the
//   stage does not rely on being told: while it plays it reads its box twice a
//   second (a timer, apart from the frames) and, finding it changed with no
//   word from a `resize` or the ResizeObserver, covers it and rebuilds once it
//   has held still (VX-1100: in her Firefox the canvas and the title stayed at
//   an older window's size, at rest). `onRefit` tells the page of every rebuild,
//   and of a box half a CSS px or more from the box it last told the page of (or
//   at another pixel ratio), so steps too small to tell one by one are told once
//   they add up (the title follows, and the page hands the show its box again:
//   ladder round 4, J1).
// - The pointer: mouse moves and clicks, a tap (a move plus a click), a drag
//   (moves), all in scene pixels. `touch: 'own'` takes every touch (the full
//   page); `'pan-y'` lets a finger still scroll the page (home).
// - The cursor: over a scene that paints its own stand-in for the pointer the
//   canvas says data-cursor="none", else "quiet"; the page's CSS draws it.
// - A box to keep clear (VX-1100, note 6): the page's title over the show. The
//   stage asks the page for it (`keepClear`, for the fit about to be made and the
//   box that fit is for) every time it makes or remakes the show, so a show made
//   at a new size is made with the new size's box; `refreshKeepClear()` asks again
//   and tells the show (the title has left, or was drawn again at the stage's
//   word, onRefit). The engine's scenes read it as they
//   are built (the city's billboard stands clear of it); nothing on screen moves
//   for it. The box the stage hands over is its host's, the one the show is
//   fitted to (on /playground the largest viewport); the page lays its title out
//   on that same box (ladder round 3, R-RV-6), so the box a show is made with is
//   where the title is while the show stands.

import type { AmbientEngine, AmbientShow, KeepClear, SceneInfo } from './engine-types.ts';
import { coverScale, fitScene, sameFit, toScenePoint, type Fit } from './fit.ts';
import { Ticker } from './ticker.ts';
import { syncClock } from './clock.ts';
import { onDevicePixelRatioChange } from './dpr.ts';

export interface StageOptions {
  /** the box: positioned, overflow hidden; the canvas is appended to it */
  host: HTMLElement;
  scene: string;
  fps: number;
  pixelPoints: number;
  touch: 'own' | 'pan-y';
  /** a fixed scene size shown at the box's size (home's previews); else the sizing rule */
  fixed?: { width: number; height: number };
  /** false: the show only plays; the pointer passes through to what is under it (a preview's link) */
  interactive?: boolean;
  /** the canvas's text alternative (without one the canvas is aria-hidden: the still beside it names the scene) */
  label?: (scene: string) => string;
  /** the scene on screen changed (also called once with the first scene) */
  onScene?: (scene: string, info: SceneInfo | undefined) => void;
  /** after each painted step */
  onFrame?: (show: AmbientShow) => void;
  /** the first frame is on the canvas */
  onLive?: () => void;
  /** after a resize, or when it noticed by itself: the stage has remade the show at its box's size (always told),
   *  or kept its fit for a box half a CSS px or more from the box it last told the page of, or at another pixel
   *  ratio (the box the show was first made at, else the box at its last word: VX-1100, ladder round 4, J1) */
  onRefit?: () => void;
  /** the box of the picture the show keeps clear, in scene pixels, for the fit it is made at and the host's
   *  box that fit is for (null: a fixed scene size); null or none: nothing. Asked at every build and by
   *  refreshKeepClear() */
  keepClear?: (fit: Fit, box: StageBox | null) => KeepClear | null;
}

/** The host's box a show is fitted to, CSS px (what the page's keepClear is told; /playground lays its title out
 *  on it too: VX-1100, R-RV-6). The one type for it: ./title-pixels.ts takes it too (ladder round 4, J6). */
export interface StageBox {
  width: number;
  height: number;
  /** the screen's pixel ratio it was read at: for the box a show is fitted to, that fit's (ladder round 4, J4) */
  devicePixelRatio: number;
}

/** The host's box, CSS px, and the screen's pixel ratio it was read at. */
interface Box {
  w: number;
  h: number;
  dpr: number;
}
const stageBox = (b: Box | null): StageBox | null => (b ? { width: b.w, height: b.h, devicePixelRatio: b.dpr } : null);
const sameBox = (a: Box | null, b: Box | null) =>
  !!a && !!b && Math.abs(a.w - b.w) < 0.5 && Math.abs(a.h - b.h) < 0.5 && a.dpr === b.dpr;

/** How often a playing stage reads its own box (ms): cheap, and nothing per frame. */
const CHECK_MS = 500;

export class Stage {
  readonly canvas: HTMLCanvasElement;
  show: AmbientShow | null = null;
  fit: Fit | null = null;
  readonly info: Map<string, SceneInfo>;

  private readonly engine: AmbientEngine;
  private readonly o: StageOptions;
  private readonly ctx: CanvasRenderingContext2D;
  private readonly ticker: Ticker;
  private raf = 0;
  private wanted = false;
  private onScreen = true;
  private destroyed = false;
  private live = false;
  private scene = '';
  private resizeTimer = 0;
  /** the box the show was last fitted to; the box the last check read; the box the page was last told of (onRefit:
   *  first, the box the show was first made at) */
  private fittedBox: Box | null = null;
  private checkedBox: Box | null = null;
  private toldBox: Box | null = null;
  private checkTimer = 0;
  private io: IntersectionObserver | null = null;
  private ro: ResizeObserver | null = null;
  private readonly cleanups: (() => void)[] = [];

  constructor(engine: AmbientEngine, o: StageOptions) {
    this.engine = engine;
    this.o = o;
    this.info = new Map(engine.scenes.map((s) => [s.name, s]));
    this.ticker = new Ticker(o.fps);

    const c = document.createElement('canvas');
    c.className = 'pg-canvas';
    // a text alternative when the page asks for one; else the page's still
    // (its alt) names the scene and the canvas is only a picture of it
    if (o.label) c.setAttribute('role', 'img');
    else c.setAttribute('aria-hidden', 'true');
    c.style.position = 'absolute';
    c.style.left = '0';
    c.style.top = '0';
    c.style.touchAction = o.touch === 'own' ? 'none' : 'pan-y';
    if (o.interactive === false) c.style.pointerEvents = 'none';
    if (o.fixed) {
      c.style.width = '100%';
      c.style.height = '100%';
    } else {
      c.style.imageRendering = 'pixelated';
      // the floor under the stretch below, by layout alone: a canvas never narrower or shorter than its
      // box (CSS `max(…px, 100%)`), its picture stretched to cover it keeping its shape, from the top
      // left as the rebuilt one sits. A paint before any script has run on a resize (headless Firefox's
      // screenshot mid-resize does; a macOS live resize can) leaves no strip uncovered.
      c.style.objectFit = 'cover';
      c.style.objectPosition = '0px 0px';
    }
    this.canvas = c;
    this.ctx = c.getContext('2d', { alpha: false }) as CanvasRenderingContext2D;
    o.host.appendChild(c);

    try {
      this.build(o.scene);
    } catch (err) {
      // an engine that cannot make the show leaves nothing behind: the still stays
      c.remove();
      throw err;
    }
    // the page lays its title out on the box the show is first made at (it reads that box itself)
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
  sceneInfo(name = this.show?.scene ?? this.scene): SceneInfo | undefined {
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
      /* already gone */
    }
    this.show = null;
    this.canvas.remove();
  };

  // ---------------------------------------------------------------------------

  private hostBox(): Box {
    const r = this.o.host.getBoundingClientRect();
    return { w: r.width, h: r.height, dpr: window.devicePixelRatio || 1 };
  }

  private measure(box: Box | null): Fit {
    if (this.o.fixed || !box) {
      const { width, height } = this.o.fixed ?? { width: 1, height: 1 };
      return { k: 1, width, height, cssWidth: width, cssHeight: height };
    }
    return fitScene({
      boxWidth: box.w,
      boxHeight: box.h,
      devicePixelRatio: box.dpr,
      pixelPoints: this.o.pixelPoints,
      minSide: this.engine.minSide, // never a size the engine refuses
    });
  }

  /** Stretch the picture on screen to cover `box` at once, keeping its shape (./fit.ts coverScale):
   *  whole-pixel sharpness waits for the rebuild, but no strip of the box is left uncovered. */
  private cover(box: Box) {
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
  private refit(box = this.hostBox()) {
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
        // the old show stays (it was only replaced once the new one stood), stretched to cover; the
        // next change of the box tries again
        console.warn('playground: the show kept its old size', err);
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
  private check = () => {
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
  private build(scene: string, known?: Box) {
    const box = this.o.fixed ? null : (known ?? this.hostBox());
    const fit = this.measure(box);
    const old = this.show;
    // the box for THIS fit: a show remade at a new size is made with the new size's box
    const keepClear = this.o.keepClear?.(fit, stageBox(box)) ?? null;
    const show = old
      ? old.remake({ width: fit.width, height: fit.height, keepClear })
      : this.engine.createShow({ scene, width: fit.width, height: fit.height, fps: this.o.fps, keepClear });
    show.step(1 / this.o.fps);
    try {
      old?.destroy();
    } catch {
      /* already gone */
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

  private paint() {
    const show = this.show;
    if (!show) return;
    this.ctx.putImageData(new ImageData(show.frame as Uint8ClampedArray<ArrayBuffer>, show.width, show.height), 0, 0);
    if (!this.live) {
      this.live = true;
      this.o.host.dataset.live = '';
      this.o.onLive?.();
    }
    const on = show.scene; // null only once destroyed
    if (on !== null && on !== this.scene) {
      this.scene = on;
      const info = this.info.get(this.scene);
      this.canvas.dataset.cursor = info?.drawsPointer ? 'none' : 'quiet';
      const label = this.o.label?.(this.scene);
      if (label) this.canvas.setAttribute('aria-label', label);
      this.o.onScene?.(this.scene, info);
    }
    this.o.onFrame?.(show);
  }

  private loop = (now: number) => {
    this.raf = requestAnimationFrame(this.loop);
    const dt = this.ticker.tick(now);
    if (dt === null || !this.show) return;
    try {
      this.show.step(dt);
      this.paint();
    } catch (err) {
      // a show that fails stops where it is; the page stays usable
      console.warn('playground: the show stopped', err);
      this.wanted = false;
      this.update();
    }
  };

  private update() {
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

  private on(target: EventTarget, type: string, fn: (e: any) => void) {
    target.addEventListener(type, fn);
    this.cleanups.push(() => target.removeEventListener(type, fn));
  }

  private point(e: PointerEvent | MouseEvent) {
    const show = this.show;
    if (!show) return null;
    return toScenePoint(e.clientX, e.clientY, this.canvas.getBoundingClientRect(), show.width, show.height);
  }

  private listen() {
    this.on(document, 'visibilitychange', () => this.update());
    this.on(document, 'astro:before-swap', this.destroy);

    this.io = new IntersectionObserver((entries) => {
      this.onScreen = entries[entries.length - 1].isIntersecting;
      this.update();
    });
    this.io.observe(this.o.host);

    if (!this.o.fixed) {
      // a resize, the observer, a new pixel ratio: cover the box at once, rebuild once it settles
      const changed = () => {
        if (this.destroyed || !this.show) return;
        this.cover(this.hostBox());
        window.clearTimeout(this.resizeTimer);
        this.resizeTimer = window.setTimeout(() => this.refit(), 200);
      };
      this.ro = new ResizeObserver(changed);
      this.ro.observe(this.o.host);
      this.on(window, 'resize', changed);
      this.cleanups.push(onDevicePixelRatioChange(changed));
    }

    if (this.o.interactive === false) return;
    const moved = (e: PointerEvent) => {
      const p = this.point(e);
      if (p) this.show?.pointerMoved(p.x, p.y);
    };
    this.on(this.canvas, 'pointermove', moved);
    this.on(this.canvas, 'pointerdown', (e: PointerEvent) => {
      if (e.pointerType !== 'mouse') moved(e); // a tap is a move plus a click
    });
    this.on(this.canvas, 'pointerleave', (e: PointerEvent) => {
      // a lifted finger leaves the scene to its own four-second rest
      if (e.pointerType === 'mouse') this.show?.pointerLeft();
    });
    this.on(this.canvas, 'click', (e: MouseEvent) => {
      const p = this.point(e);
      if (p) this.show?.pointerClicked(p.x, p.y);
    });
  }
}
