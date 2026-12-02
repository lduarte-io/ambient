// The /playground title, drawn on a pixel grid so it belongs to the art. Pure
// (scripts/playground.test.mjs); the drawing itself is ./title.ts.
//
// The words are set in a real typeface on a small offscreen canvas, one canvas
// pixel per TITLE pixel, then thresholded to hard pixels: a pixel the glyph
// covers past TITLE_THRESHOLD (of 255) is ink, every other one is clear. Each ink
// pixel casts a one-pixel soft dark drop down and to the right, for legibility
// over a bright scene. A title pixel is about two thirds of the scene's pixel.
//
// THE TYPE (one place to change it — candidate 3 of
// notes/runs/vx-1099/title-fonts.png): every word but the last in Instrument
// Serif, the last in its italic ("planet" roman, "lillian" italic). For the
// alternate, candidate 10 (Cormorant italic, every word), set both faces to
// 'italic 500 {px}px "Cormorant"' and add Cormorant to the font link in
// src/layouts/PlaygroundLayout.astro (`family=Cormorant:ital,wght@1,500`).

// the stage's box, CSS px (`.pg-stage` on /playground: the box the show is fitted to); a type only, erased
import type { StageBox } from './stage.ts';

export const TITLE_ROMAN = '400 {px}px "Instrument Serif", "Times New Roman", serif';
export const TITLE_ITALIC = 'italic 400 {px}px "Instrument Serif", "Times New Roman", serif';
export const TITLE_THRESHOLD = 110;

/** cream on a colour scene, pure white on a black-and-white one */
export const INK_COLOR: readonly [number, number, number] = [0xf4, 0xef, 0xe1];
export const INK_MONO: readonly [number, number, number] = [0xff, 0xff, 0xff];
/** the drop: near-black, partly see-through ("soft") */
export const DROP: readonly [number, number, number, number] = [6, 8, 16, 190];

export const fontFor = (face: string, px: number) => face.replace('{px}', String(Math.max(1, Math.round(px))));

/** The title in runs: every word but the last roman, the last italic. */
export function titleRuns(title: string): { text: string; italic: boolean }[] {
  const words = title.trim().split(/\s+/).filter(Boolean);
  if (words.length === 0) return [];
  if (words.length === 1) return [{ text: words[0], italic: true }];
  return [
    { text: words.slice(0, -1).join(' ') + ' ', italic: false },
    { text: words[words.length - 1], italic: true },
  ];
}

/** Title pixel in device pixels: about two thirds of the scene's pixel, at least one. */
export const titlePixel = (k: number) => Math.max(1, Math.round((k * 2) / 3));

/** What the title was drawn for: the scene's pixel (k, device pixels) and its ink (mono: pure white); on
 *  /playground also the box it was laid out on (`on`: the stage's own, CSS px, and the screen's pixel ratio then).
 *  Home leaves `on` out: its window's own observer draws it again when its box changes. */
export interface TitleDrawnFor {
  k: number;
  mono: boolean;
  on?: StageBox;
}

/**
 * Whether the title, drawn for `drawn`, is drawn again for `now`.
 * Before the show the title is drawn at a fallback k (the sizing rule without the engine's
 * smallest side) and with the ink the build knew; the show's k can be smaller (a short window,
 * where the engine's floor makes the pixels smaller), and the engine knows the scene's colour.
 * On /playground it is drawn again too when the box it is laid out on, the stage's own, or the
 * pixel ratio has changed (VX-1100, ladder round 3, R-RV-6) — and never for the window alone: a
 * phone's browser bar changes the window's height, not the stage's. The two boxes compared are
 * two reads of the one element. `drawn` is null while the title has not been drawn: its fonts'
 * promise draws it later, by then with the show's own k and ink, on the box as it is then.
 */
export function titleNeedsRedraw(drawn: TitleDrawnFor | null, now: TitleDrawnFor): boolean {
  if (drawn === null) return false;
  if (drawn.k !== now.k || drawn.mono !== now.mono) return true;
  const a = drawn.on;
  const b = now.on;
  if (!a && !b) return false;
  return !(a && b && a.width === b.width && a.height === b.height && a.devicePixelRatio === b.devicePixelRatio);
}

/** The share of the viewport's width the title spans: half on a laptop, more on a phone. */
export function titleWidthShare(viewportCssWidth: number): number {
  const w = viewportCssWidth;
  if (!(w > 0)) return 0.5;
  if (w <= 480) return 0.84;
  if (w >= 1000) return 0.5;
  return 0.84 - ((w - 480) / 520) * 0.34;
}

/** The title's height at most this share of its box's height. */
export const TITLE_MAX_HEIGHT_SHARE = 0.2;
/** Its middle this far down its box: a little above the middle. */
export const TITLE_CENTER_Y = 0.42;
/** Clear title pixels round the type on its canvas (each side); one more holds the drop. */
export const TITLE_PAD = 2;

/** Where the title sits and how big it is drawn: the sizing rule's inputs. */
export interface TitleBox {
  /** the scene's device pixels per scene pixel (the stage's fit) */
  k: number;
  devicePixelRatio: number;
  /** the box the title sits in, CSS px: on /playground the stage's own (`.pg-stage`, the box the show is fitted
   *  to: stageTitleBox), on home its window */
  viewportWidth: number;
  viewportHeight: number;
  /** the share of the width the title spans; without one, the page's own rule (titleWidthShare) */
  widthShare?: number;
}

/** What the sizing rule asks of the title, in title pixels: the width it spans and the most it may stand. */
export function titleAsk(l: TitleBox) {
  const tp = titlePixel(l.k);
  const dpr = l.devicePixelRatio || 1;
  const share = l.widthShare ?? titleWidthShare(l.viewportWidth);
  const wantWidth = Math.max(40, Math.round((share * l.viewportWidth * dpr) / tp));
  const maxHeight = Math.max(16, Math.round((TITLE_MAX_HEIGHT_SHARE * l.viewportHeight * dpr) / tp));
  return { tp, dpr, wantWidth, maxHeight };
}

/** The type's measure at a size, in title pixels (the canvas's measureText, summed over the runs). */
export type TitleMeasure = (px: number) => { width: number; ascent: number; descent: number };

/**
 * Where the title goes, from its type's measure (./title.ts draws it there): the type size that spans the
 * width asked, or the height cap if that comes first; the canvas in title pixels (the type, its pad and
 * its drop); and where that canvas sits, CSS px, on whole device pixels, centred across its box with its
 * middle at TITLE_CENTER_Y. Pure: the arithmetic the drawing has always done, out where a test can hold it
 * against titleBounds.
 */
export function titlePlacement(measure: TitleMeasure, l: TitleBox) {
  const { tp, dpr, wantWidth, maxHeight } = titleAsk(l);
  const ref = measure(100);
  let px = (100 * wantWidth) / ref.width;
  const tall = ((ref.ascent + ref.descent) * px) / 100;
  if (tall > maxHeight) px = (px * maxHeight) / tall;
  px = Math.max(8, Math.round(px));
  const m = measure(px);
  const w = Math.ceil(m.width) + TITLE_PAD * 2 + 1;
  const h = Math.ceil(m.ascent + m.descent) + TITLE_PAD * 2 + 1;
  const cssWidth = (w * tp) / dpr;
  const cssHeight = (h * tp) / dpr;
  const left = Math.round((l.viewportWidth * dpr - w * tp) / 2) / dpr;
  const top = Math.round(l.viewportHeight * dpr * TITLE_CENTER_Y - (h * tp) / 2) / dpr;
  return { tp, px, ascent: m.ascent, w, h, left, top, cssWidth, cssHeight };
}

/** How much wider and taller than asked the drawn type may come out: its size rounds to a whole px (at the
 *  8 px floor, up to 1/16 more), and a face does not scale quite linearly. */
const TITLE_SLACK = 1.07;

/**
 * The largest box the title can occupy over a box of viewportWidth × viewportHeight, CSS px — from the
 * sizing rule alone, with no font: it spans at most the width asked (wantWidth) and stands at most the
 * height cap (maxHeight), each with TITLE_SLACK and the canvas's pad and drop, centred across its box with
 * its middle at TITLE_CENTER_Y, and a device pixel more each side for the placing's rounding. The drawn
 * title always lies inside it (scripts/playground.test.mjs, and in the browsers on the real faces): it is
 * the box a show keeps clear (VX-1100, note 6: the city's billboard is never under the title). It is
 * taller than the title wherever the width comes first (a laptop's title stands about two thirds of the
 * cap): the price of needing no font, and of being right before the faces have loaded. With `subtitle` (the
 * line under the title, when the data has one: SubtitleLine) it reaches down over that line too, and is as
 * wide as it where it is wider (VX-1100, ladder round 1, F4); without one it is exactly the box above.
 */
export function titleBounds(
  l: TitleBox,
  subtitle: SubtitleLine | null = null,
): { left: number; top: number; width: number; height: number } {
  const { tp, dpr, wantWidth, maxHeight } = titleAsk(l);
  const w = Math.ceil(wantWidth * TITLE_SLACK) + TITLE_PAD * 2 + 2;
  const h = Math.ceil(maxHeight * TITLE_SLACK) + TITLE_PAD * 2 + 2;
  const cssWidth = (w * tp) / dpr;
  const cssHeight = (h * tp) / dpr;
  const left = (l.viewportWidth - cssWidth) / 2 - 1 / dpr;
  const top = l.viewportHeight * TITLE_CENTER_Y - cssHeight / 2 - 1 / dpr;
  const box = { left, top, width: cssWidth + 2 / dpr, height: cssHeight + 2 / dpr };
  const sub = subtitleOrNone(subtitle);
  if (!sub) return box;
  // The subtitle hangs from the drawn title's bottom (`--pg-title-bottom`), which lies inside this box, so its
  // line ends at most its gap and its height below the box's bottom; before the title is drawn it waits at
  // SUBTITLE_FALLBACK_TOP of its box's height (on /playground the stage's, its containing block: the box the title
  // is laid out on), above the box's bottom at every size (pinned). It is centred across that box, as wide as its
  // words, never wider than the box: the box widens to it if it must.
  const half = Math.min(sub.width, l.viewportWidth) / 2 + 1 / dpr;
  const x0 = Math.min(box.left, l.viewportWidth / 2 - half);
  const x1 = Math.max(box.left + box.width, l.viewportWidth / 2 + half);
  return { left: x0, top, width: x1 - x0, height: box.height + sub.gap + sub.height };
}

/**
 * Where /playground's title is laid out (VX-1100, ladder round 3, R-RV-6): on the stage's own box (`.pg-stage`,
 * `100lvh`: the box the show is fitted to, which the Stage reads from the same element), never the window's. A
 * phone's browser bar changes the window's height and not the stage's, so the title does not move when the bar
 * comes or goes, and the show, which is not remade for the bar, keeps a box that is where the title is. In a
 * laptop's browser the stage's box is the window's, and the title is where it always was (pinned; under a browser
 * zoom that makes the window a fraction of a CSS px wide, the window's size reads rounded and the stage's does
 * not: the title centres on the stage's). The sizing rule's inputs, for ./title.ts's drawing (titlePlacement) and
 * for the box below (titleBounds): one measure for both, at the pixel ratio the box carries (ladder round 4, J4).
 */
export function stageTitleBox(stage: StageBox, k: number): TitleBox {
  return { k, devicePixelRatio: stage.devicePixelRatio, viewportWidth: stage.width, viewportHeight: stage.height };
}

/**
 * The box /playground tells a show at scene pixel `k` to keep clear while the title is up (VX-1100, note 6;
 * ladder round 3, R-RV-6), in the show's scene pixels: the title's box (titleBounds: the sizing rule alone, no
 * font) laid out on the stage's own box (stageTitleBox), with the subtitle's line riding it when there is one.
 * The page hands each show this, for the box the Stage fitted it to, at the pixel ratio of that fit (the box
 * carries it: ladder round 4, J4); it is right for as long as that show stands, since the title is laid out on that
 * same box.
 */
export function stageKeepClear(
  stage: StageBox,
  k: number,
  subtitle: SubtitleLine | null = null,
): { x: number; y: number; width: number; height: number } {
  return cssBoxToScene(titleBounds(stageTitleBox(stage, k), subtitle), k, stage.devicePixelRatio);
}

/**
 * The subtitle's line under the title (src/pages/playground.astro's `.pg-subtitle`, when the data has one),
 * CSS px, read off its element: `gap`, its margin above it (the line is placed at the drawn title's bottom
 * plus that); `height`, its box's height (every line, should it wrap); `width`, the width of its words.
 */
export interface SubtitleLine {
  gap: number;
  height: number;
  width: number;
}

/** Where `.pg-subtitle` waits before the title is drawn: its CSS fallback, `top: var(--pg-title-bottom, 52%)` —
 *  of its containing block, the stage (`.pg-stage`), the box the title is laid out on. */
export const SUBTITLE_FALLBACK_TOP = 0.52;

/** A subtitle line with real numbers in it and a height, else none (nonsense never stretches the box). */
function subtitleOrNone(s: SubtitleLine | null | undefined): SubtitleLine | null {
  if (!s) return null;
  const n = (v: number) => (Number.isFinite(v) && v > 0 ? v : 0);
  const line = { gap: n(s.gap), height: n(s.height), width: n(s.width) };
  return line.height > 0 ? line : null;
}

/** A CSS box over a canvas laid from its box's top left at k device pixels per scene pixel, in the
 *  scene's pixels (y down): the box a show is told to keep clear. */
export function cssBoxToScene(
  b: { left: number; top: number; width: number; height: number },
  k: number,
  devicePixelRatio: number,
): { x: number; y: number; width: number; height: number } {
  const s = (devicePixelRatio || 1) / k;
  return { x: b.left * s, y: b.top * s, width: b.width * s, height: b.height * s };
}

/**
 * Hard pixels from a drawn title. `source` is the offscreen canvas's RGBA (only
 * alpha is read); the answer is the RGBA to show, same size: ink where the
 * glyph's alpha ≥ threshold, the drop one pixel down-right of ink where there is
 * no ink, clear elsewhere.
 */
export function pixelateTitle(
  source: Uint8ClampedArray,
  width: number,
  height: number,
  ink: readonly [number, number, number],
  threshold: number = TITLE_THRESHOLD,
  drop: readonly [number, number, number, number] = DROP,
): Uint8ClampedArray<ArrayBuffer> {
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

/** A seeded order for the leaving dissolve: each pixel's moment, 0 … 1 (mulberry32). */
export function dissolveMoments(count: number, seed: number): Float32Array {
  let a = seed >>> 0 || 1;
  const rand = () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  const m = new Float32Array(count);
  for (let i = 0; i < count; i++) m[i] = rand();
  return m;
}

/** The title `progress` (0 … 1) of the way through leaving: a pixel whose
 *  moment has come is clear. Writes into `out` (same size as `base`). */
export function dissolveInto(
  base: Uint8ClampedArray,
  moments: Float32Array,
  progress: number,
  out: Uint8ClampedArray<ArrayBuffer>,
): Uint8ClampedArray<ArrayBuffer> {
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
