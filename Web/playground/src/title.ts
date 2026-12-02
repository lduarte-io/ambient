// The playground's title on its pixel grid (on /playground, and over the picture
// in home's big window): set in type on a small offscreen
// canvas, thresholded to hard pixels (./title-pixels.ts — the face and the
// threshold are constants there), shown at a whole number of device pixels per
// title pixel, about two thirds of the scene's pixel. It is there on arrival;
// leave() takes it away with a random pixel dissolve, Ambient's own idiom
// (instantly under reduced motion).

import {
  INK_COLOR,
  INK_MONO,
  TITLE_ITALIC,
  TITLE_PAD,
  TITLE_ROMAN,
  TITLE_THRESHOLD,
  dissolveInto,
  dissolveMoments,
  fontFor,
  pixelateTitle,
  titlePlacement,
  titleRuns,
  type TitleBox,
} from './title-pixels.ts';

export interface TitleLayout extends TitleBox {
  /** the scene under it is black and white: pure white ink */
  mono: boolean;
}

const LEAVE_MS = 900;

export class PixelTitle {
  private readonly canvas: HTMLCanvasElement;
  private readonly runs: { text: string; italic: boolean }[];
  private base: Uint8ClampedArray<ArrayBuffer> | null = null;
  private gone = false;
  private leaving = 0;

  constructor(canvas: HTMLCanvasElement, title: string) {
    this.canvas = canvas;
    this.runs = titleRuns(title);
  }

  /** The faces are loaded (or three seconds have passed: then the fallback serif). */
  ready(): Promise<void> {
    if (!document.fonts?.load) return Promise.resolve();
    const faces = [fontFor(TITLE_ROMAN, 40), fontFor(TITLE_ITALIC, 40)];
    const load = Promise.all(faces.map((f) => document.fonts.load(f))).then(() => undefined);
    const late = new Promise<void>((r) => setTimeout(r, 3000));
    return Promise.race([load, late]).catch(() => undefined);
  }

  draw(l: TitleLayout) {
    if (this.gone || this.runs.length === 0) return;
    const scratch = document.createElement('canvas');
    const sc = scratch.getContext('2d', { willReadFrequently: true })!;
    const measure = (px: number) => {
      let width = 0;
      let ascent = 0;
      let descent = 0;
      let right = 0;
      for (const run of this.runs) {
        sc.font = fontFor(run.italic ? TITLE_ITALIC : TITLE_ROMAN, px);
        const m = sc.measureText(run.text);
        right = width + Math.max(m.width, m.actualBoundingBoxRight || 0);
        width += m.width;
        ascent = Math.max(ascent, m.actualBoundingBoxAscent || px * 0.8);
        descent = Math.max(descent, m.actualBoundingBoxDescent || px * 0.25);
      }
      return { width: Math.max(width, right), ascent, descent };
    };
    // the size and the place (./title-pixels.ts, where titleBounds holds the box it never leaves)
    const p = titlePlacement(measure, l);
    const { px, w, h } = p;

    scratch.width = w;
    scratch.height = h;
    sc.fillStyle = '#fff';
    sc.textBaseline = 'alphabetic';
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
    // placed on whole device pixels, so its pixels stay square and sharp
    c.style.left = `${p.left}px`;
    c.style.top = `${p.top}px`;
    c.parentElement?.style.setProperty('--pg-title-bottom', `${p.top + p.cssHeight}px`);
    c.getContext('2d')!.putImageData(new ImageData(this.base, w, h), 0, 0);
    c.dataset.drawn = '';
  }

  /** Leave with a random pixel dissolve; `instant` under reduced motion. */
  leave(instant: boolean): Promise<void> {
    if (this.gone) return Promise.resolve();
    this.gone = true;
    const c = this.canvas;
    const base = this.base;
    if (instant || !base) {
      c.hidden = true;
      return Promise.resolve();
    }
    const ctx = c.getContext('2d')!;
    const moments = dissolveMoments(base.length / 4, (Math.random() * 2 ** 31) | 0);
    const out = new Uint8ClampedArray(base.length);
    const start = performance.now();
    return new Promise((resolve) => {
      const frame = (now: number) => {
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
}
