// The engine contract, as the page calls it: ONE source, the engine's own
// ambient-engine.d.ts in Web/dist beside its loader (the authority, by
// Web/README.md). The page types against it alone; the stand-in (./standin.ts,
// tests only) implements it, refusals included, so the page's handling of a
// refusal (a size under the engine's minimum, a scene the engine lacks) can be
// exercised without the real module. Type-only: nothing here reaches a bundle.

import type { AmbientEngine, AmbientShow, loadAmbient } from '../../dist/ambient-engine.js';

export type { AmbientEngine, AmbientShow, ClockOptions, KeepClear, SceneInfo } from '../../dist/ambient-engine.js';

/** What `createShow` takes. */
export type ShowOptions = Parameters<AmbientEngine['createShow']>[0];

/** What a show's `remake` takes. */
export type RemakeOptions = Parameters<AmbientShow['remake']>[0];

export type LoadAmbient = typeof loadAmbient;
