// How big a scene is, and where a pointer lands on it. Pure: no DOM, so
// scripts/playground.test.mjs runs it in Node.
//
// The sizing rule. Ambient paints a scene in its own pixels and the Mac shows
// each one as a square of `pixelPoints` points (3, her setting). On the web the
// same holds, in WHOLE device pixels, never a fraction and never smoothed: given
// the box to fill (CSS px), the screen's devicePixelRatio and pixelPoints, pick k
// device pixels per scene pixel and a scene just big enough to cover the box.
// The canvas is the scene's size; its CSS size is scene × k / dpr, so it overhangs
// the box by less than one scene pixel (the box hides it).
//
//   - k starts as round(pixelPoints × dpr): 6 on a 2× laptop, 9 on a 3× phone.
//   - The scene is at least MIN_SCENE_WIDTH wide: on a narrow phone the pixel
//     gets smaller rather than the scene narrower (all fourteen scenes compose
//     well at 240 × 480 portrait), so a phone fills its screen, no letterbox.
//   - The scene is at most MAX_SCENE_WIDTH wide: a huge monitor gets bigger
//     pixels instead of a costlier scene.
//   - It is at most MAX_SCENE_HEIGHT tall too, unless that would make it
//     narrower than the minimum (the width bounds win).
//   - A box narrower than the minimum even at k = 1 gets k = 1: it cannot do
//     better without a fraction.
//   - Neither side is ever under `minSide`, the engine's own floor
//     (engine.minSide, 64: below it some scenes cannot lay themselves out, and
//     the engine refuses the show). A short window — devtools docked below, a
//     pop-up — gets smaller pixels instead; a box shorter than the floor even
//     at k = 1 gets a scene of the floor's height, and the box hides the rest.
//     The Stage passes the engine's value; without one there is no floor.

export const MIN_SCENE_WIDTH = 240;
export const MAX_SCENE_WIDTH = 864;
export const MAX_SCENE_HEIGHT = 864;

export interface FitInput {
  /** the box to cover, CSS px */
  boxWidth: number;
  boxHeight: number;
  devicePixelRatio: number;
  /** points per scene pixel at 1× (Ambient's pixelScale) */
  pixelPoints: number;
  minWidth?: number;
  maxWidth?: number;
  maxHeight?: number;
  /** the engine's smallest side (engine.minSide); default none */
  minSide?: number;
}

export interface Fit {
  /** device pixels per scene pixel, a whole number ≥ 1 */
  k: number;
  /** the scene (and the canvas element) in scene pixels */
  width: number;
  height: number;
  /** the canvas's CSS size: scene × k / dpr */
  cssWidth: number;
  cssHeight: number;
}

const finiteOr = (v: number, fallback: number) => (Number.isFinite(v) && v > 0 ? v : fallback);

export function fitScene(input: FitInput): Fit {
  const dpr = finiteOr(input.devicePixelRatio, 1);
  const minW = input.minWidth ?? MIN_SCENE_WIDTH;
  const maxW = input.maxWidth ?? MAX_SCENE_WIDTH;
  const maxH = input.maxHeight ?? MAX_SCENE_HEIGHT;
  const minSide = Math.max(1, Math.floor(finiteOr(input.minSide ?? 1, 1)));
  // the box in device pixels, rounded up so the scene covers it (a hair of
  // float noise — 390 × 3 = 1170.0000000000002 — is not a pixel)
  const bw = Math.max(1, Math.ceil(finiteOr(input.boxWidth, 1) * dpr - 1e-6));
  const bh = Math.max(1, Math.ceil(finiteOr(input.boxHeight, 1) * dpr - 1e-6));

  // the largest k that keeps both sides at or over the floor (none without one)
  const floorK = minSide > 1 ? Math.max(1, Math.floor(Math.min(bw, bh) / minSide)) : Infinity;
  const ideal = Math.max(1, Math.round(finiteOr(input.pixelPoints, 1) * dpr));
  let lo = Math.max(1, Math.ceil(bw / maxW));
  const hi = Math.max(lo, Math.floor(bw / minW));
  lo = Math.min(hi, Math.max(lo, Math.ceil(bh / maxH)));
  // the engine's floor wins over the width bounds: they are a preference, it is a refusal
  const k = Math.min(hi, Math.max(lo, ideal), floorK);

  const width = Math.max(minSide, Math.ceil(bw / k));
  const height = Math.max(minSide, Math.ceil(bh / k));
  return { k, width, height, cssWidth: (width * k) / dpr, cssHeight: (height * k) / dpr };
}

/** Two fits that would paint the same canvas. */
export const sameFit = (a: Fit | null, b: Fit | null) =>
  !!a && !!b && a.k === b.k && a.width === b.width && a.height === b.height;

/**
 * How much to stretch a canvas shown at `fit`'s CSS size so that it covers a box of
 * boxWidth × boxHeight CSS px at once, keeping its shape: 1 when it already covers it.
 * The stage does this the moment its box grows (VX-1100, note 3): a fraction of a
 * pixel's sharpness is lost until the show is rebuilt at the new size, but no strip of
 * the box is ever left uncovered. Nonsense in gives 1.
 */
export function coverScale(fit: Pick<Fit, 'cssWidth' | 'cssHeight'>, boxWidth: number, boxHeight: number): number {
  const sx = boxWidth / fit.cssWidth;
  const sy = boxHeight / fit.cssHeight;
  const s = Math.max(1, Number.isFinite(sx) ? sx : 1, Number.isFinite(sy) ? sy : 1);
  return Number.isFinite(s) ? s : 1;
}

export interface Rect {
  left: number;
  top: number;
  width: number;
  height: number;
}

/** A pointer at (clientX, clientY) over a canvas drawn in `rect` (its CSS
 *  box), as scene pixels, y down; null when it is outside the canvas. */
export function toScenePoint(
  clientX: number,
  clientY: number,
  rect: Rect,
  sceneWidth: number,
  sceneHeight: number,
): { x: number; y: number } | null {
  if (!(rect.width > 0 && rect.height > 0)) return null;
  const u = (clientX - rect.left) / rect.width;
  const v = (clientY - rect.top) / rect.height;
  if (u < 0 || v < 0 || u >= 1 || v >= 1) return null;
  return { x: u * sceneWidth, y: v * sceneHeight };
}
