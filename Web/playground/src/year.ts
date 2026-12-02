// Seasons and speeds, as Ambient counts them. Pure (scripts/playground.test.mjs).
//
// A seasonal scene's year runs 0 … 1 from the first day of spring
// (yearPhase() in the engine contract), in four equal quarters: spring,
// summer, autumn, winter (Ambient's own rule, `Int(yearPhase * 4) % 4`).
//
// The quarters are the calendar, not the look: early in the spring quarter
// the valley is still under snow and the high country's meadow white. So
// each scene with a year names its own POINTS (the engine's
// SceneInfo.seasons, VX-1100): the phases where spring, summer, autumn and
// winter each read as themselves. With them:
//   - a season glyph turns the year to that season's point;
//   - the year reads as the season whose point it is at or past (before
//     spring's point it is still winter), and that glyph is the lit one;
//   - a press does nothing only when the year already reads as that season
//     (in it, at or past its point); otherwise it turns the year there,
//     forward, as every seek does.
// Without points (an engine from before them, or the dev stand-in without
// the engine's catalog), the quarters: a glyph aims SEASON_LEAD into its
// quarter, and the quarter showing is the lit one.

export const SEASONS = ['spring', 'summer', 'autumn', 'winter'] as const;
export type Season = (typeof SEASONS)[number];

/** Without a scene's own points: how far into a quarter a glyph aims, as a
 *  fraction of the YEAR (0.06 ≈ three weeks; a season is 0.25). */
export const SEASON_LEAD = 0.06;

/** A scene's points: where spring, summer, autumn and winter read as themselves. */
export type SeasonPoints = readonly [number, number, number, number];

/** `v` as a scene's points: four finite phases in 0 … 1, increasing; else null. */
export function seasonPoints(v: unknown): SeasonPoints | null {
  if (!Array.isArray(v) || v.length !== 4) return null;
  if (!v.every((p) => typeof p === 'number' && Number.isFinite(p) && p >= 0 && p < 1)) return null;
  for (let i = 1; i < 4; i++) if (!(v[i] > v[i - 1])) return null;
  return v as unknown as SeasonPoints;
}

const seasonIndex = (season: number) => ((Math.round(season) % 4) + 4) % 4;

/** 0 spring · 1 summer · 2 autumn · 3 winter; wraps any phase into the year. */
export function seasonOf(phase: number): number {
  const p = phase - Math.floor(phase); // 1.0 is the next spring; −0.1 is winter
  return Math.min(3, Math.floor(p * 4));
}

/** The phase a season glyph turns the year to: the scene's point for that
 *  season, or without points SEASON_LEAD into its quarter. */
export function seasonTarget(season: number, points?: unknown): number {
  const s = seasonIndex(season);
  return seasonPoints(points)?.[s] ?? s / 4 + SEASON_LEAD;
}

/** The season a scene's year reads as at `phase` (0 spring … 3 winter): the
 *  last of its points at or before the phase, wrapping (before spring's point,
 *  winter); without points, the quarter. The glyph the page lights. */
export function seasonAt(phase: number, points?: unknown): number {
  const P = seasonPoints(points);
  if (!P) return seasonOf(phase);
  const p = phase - Math.floor(phase);
  let s = 3;
  for (let i = 0; i < 4; i++) if (p >= P[i]) s = i;
  return s;
}

/**
 * What a press of season glyph `season` does to a year at `phase`, in a scene
 * with these points: the phase to turn it to, or null for nothing. Nothing only
 * when the year already reads as that season, in it at or past its point
 * (VX-1100's C5, narrowing DECISIONS #113's PROVISIONAL "the season already
 * showing does nothing"): spring pressed early in the spring quarter, while the
 * valley is still under snow, turns the year to the valley's spring.
 */
export function seasonPress(phase: number | null, season: number, points?: unknown): number | null {
  if (phase === null || !Number.isFinite(phase)) return null;
  if (seasonAt(phase, points) === seasonIndex(season)) return null;
  return seasonTarget(season, points);
}

// The speed keys' steps (Ambient's SpeedSteps): ½× 1× 2× 4× 8× 16× 32×. ↑ goes
// to the next step above, ↓ to the next below; at either end it stays.
export const SPEED_STEPS = [0.5, 1, 2, 4, 8, 16, 32] as const;

const clampSpeed = (s: number) =>
  Number.isFinite(s) ? Math.min(SPEED_STEPS[SPEED_STEPS.length - 1], Math.max(SPEED_STEPS[0], s)) : 1;

export function speedUp(speed: number): number {
  const s = clampSpeed(speed);
  return SPEED_STEPS.find((x) => x > s) ?? s;
}

export function speedDown(speed: number): number {
  const s = clampSpeed(speed);
  return [...SPEED_STEPS].reverse().find((x) => x < s) ?? s;
}

/** "½×", "1×", "8×" — what the controls show. */
export function speedLabel(speed: number): string {
  const s = clampSpeed(speed);
  return `${s === 0.5 ? '½' : String(s)}×`;
}
