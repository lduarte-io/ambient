// The scenes' clock, set from the page: apart from ./engine.ts (which finds the
// engine with Vite's import.meta.glob) so the stage that calls it can be loaded
// by itself, in the tests too (scripts/playground-stage.test.mjs).

import { clockHour, clockStart } from './address.ts';
import type { AmbientEngine } from './engine-types.ts';

/** Visitor's clock and zone, for the scenes that follow the day (the koi pond's light, the city's
 *  billboard) — or, when the address pins an hour (`?hour=15`, ./address.ts), today at that hour. */
export function syncClock(engine: AmbientEngine) {
  try {
    const start = clockStart(new Date(), clockHour(location.search));
    engine.setClock(start.getTime() / 1000, -start.getTimezoneOffset() * 60);
  } catch {
    /* a clock the engine refuses changes nothing else */
  }
}
