// When to step a show. Pure (scripts/playground.test.mjs).
//
// The page's requestAnimationFrame runs at the display's rate (60, 120, 144 Hz);
// a show steps at `fps` (30, her Ambient setting) with REAL elapsed time, so the
// scenes keep real time whatever the display. A frame steps once at least one
// step's worth of time has passed, less a small tolerance: without it a 60 Hz
// display whose second frame lands a hair early (33.2 ms) would wait a third
// frame and the show would run at 20 frames a second.
//
// `reset` after any pause (hidden tab, off screen, a new show): the first step
// after it is never the length of the pause.

export class Ticker {
  private last = -1;
  private readonly interval: number;
  private readonly tolerance: number;

  constructor(fps: number) {
    const f = Number.isFinite(fps) && fps > 0 ? Math.min(fps, 240) : 30;
    this.interval = 1000 / f;
    this.tolerance = Math.min(4, this.interval / 4);
  }

  reset(nowMs: number) {
    this.last = nowMs;
  }

  /** The seconds to step by now, or null to wait for a later frame. */
  tick(nowMs: number): number | null {
    if (this.last < 0) {
      this.last = nowMs;
      return null;
    }
    const elapsed = nowMs - this.last;
    if (elapsed + this.tolerance < this.interval) return null;
    this.last = nowMs;
    return elapsed / 1000;
  }
}
