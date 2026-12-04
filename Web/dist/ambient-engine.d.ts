// ambient-engine.d.ts — the contract of ambient-engine.js (VX-1099). Web/README.md is its prose.

/**
 * Loads ambient.wasm and returns the engine. `wasm`: the module's URL (a string is resolved against the
 * page; in Node a `file:` URL or a plain path is read from disk), a fetch Response or its promise, the
 * module's bytes, or a compiled `WebAssembly.Module`.
 * `WebAssembly.instantiateStreaming` is used where it can be, with a fallback to the bytes.
 */
export function loadAmbient(
  wasm: string | URL | BufferSource | Response | Promise<Response> | WebAssembly.Module,
): Promise<AmbientEngine>;

export interface SceneInfo {
  /** Ambient's name, e.g. "koi-color". */
  readonly name: string;
  /** Ambient's own title, e.g. "Koi color". */
  readonly title: string;
  readonly group: 'seasons' | 'water' | 'places' | 'blackAndWhite';
  /** A colour scene (false: Ambient's 1-bit black and white). */
  readonly color: boolean;
  /** The scene keeps a year (`yearPhase`, `seekYear`). */
  readonly seasonal: boolean;
  /**
   * A scene with a year: where spring, summer, autumn and winter each read as themselves, as phases of
   * `yearPhase` (0 … 1), in that order, increasing — the phase a season glyph turns the year to. The
   * quarters are the calendar; these are the look (the valley is still under snow early in the spring
   * quarter). Absent for a scene without a year.
   */
  readonly seasons?: readonly [number, number, number, number];
  /** The scene paints its own stand-in for the pointer: hide the system cursor over it. */
  readonly drawsPointer: boolean;
}

/**
 * A box of the picture, in scene pixels (y down, from the top left), that a scene keeps what the eye rests
 * on out from under (VX-1100: the page's title; the city keeps its billboard clear of it). A box with a
 * non-number in it, or no area, keeps nothing clear.
 */
export interface KeepClear {
  readonly x: number;
  readonly y: number;
  readonly width: number;
  readonly height: number;
}

export interface ClockOptions {
  /** Hold the clock at that instant until the next call (renders, tests). Default false: it runs on. */
  frozen?: boolean;
  /** 12-hour clock faces (the city's billboard). Default: the visitor's locale, read at load. */
  twelveHour?: boolean;
}

export interface AmbientEngine {
  /** The scenes, in the web play order. (`koi`, Ambient's fallback, is carried and can be asked for by
   *  name, but is not listed.) */
  readonly scenes: readonly SceneInfo[];
  /** The smallest side of a show in scene pixels (64): below it some scenes cannot lay themselves out. */
  readonly minSide: number;
  /** The largest side of a show in scene pixels (4096). */
  readonly maxSide: number;
  /**
   * The scenes' wall clock and the visitor's zone: it is `unixSeconds` now, `utcOffsetSeconds` east of
   * UTC (the city's billboard, the pond's hour, the reef's light). Called once at load with the
   * visitor's own; the clock then runs on by itself unless `frozen`.
   */
  setClock(unixSeconds: number, utcOffsetSeconds: number, options?: ClockOptions): void;
  /** Throws on a name the module does not carry, or a side outside `minSide … maxSide`. */
  createShow(o: {
    scene: string;
    width: number;
    height: number;
    /** Default: random. The same seed and size make the same scene. */
    seed?: bigint | number;
    /** Default 3 (Ambient's). */
    dissolveSeconds?: number;
    /** The rate the page steps at; Ambient caps a slow step at 2 frames' worth. Default 12 (Ambient's). */
    fps?: number;
    /** A box the scenes keep clear of as they are built (see `AmbientShow.keepClear`). Default none. */
    keepClear?: KeepClear | null;
  }): AmbientShow;
  /** Shows alive in the module (for tests). */
  readonly liveShows: number;
  /** The module's memory in bytes: it grows, never shrinks (for tests). */
  readonly memoryBytes: number;
  /** The most a seek spends running a scene on in one step, in ms (default 6: with its drawing a step stays
   *  about 8 ms at 576 × 373). */
  seekBudgetMs: number;
}

export interface AmbientShow {
  readonly width: number;
  readonly height: number;
  /** Advance by real seconds and paint. Never throws on a long gap (the Director caps it at ½ s). */
  step(dtSeconds: number): void;
  /**
   * The picture after `step`: RGBA, width × height × 4, alpha 255. A view on the module's memory: read
   * it at once (putImageData), never keep it across a step. Empty after `destroy`.
   */
  readonly frame: Uint8ClampedArray;
  /** The scene on screen (while one dissolves in, that one); null after `destroy`. */
  readonly scene: string | null;
  readonly dissolving: boolean;
  /** Ambient's pixel dissolve to that scene. Drops a seek in progress. Throws on an unknown name. */
  go(scene: string): void;
  /** The same scene afresh, from a new seed. Ignored mid-dissolve, as on the Mac. */
  restart(): void;
  /** Ambient's speed, ¼ … 32 (clamped), 1 by default. */
  speed: number;
  /** Scene pixels, y down. */
  pointerMoved(x: number, y: number): void;
  pointerLeft(): void;
  /** A move to the point, then the click (as the Mac reports a click). */
  pointerClicked(x: number, y: number): void;
  /**
   * 0 … 1 through the scene's year, or null when the scene has none. 0 = the first day of spring and
   * the seasons are the quarters (0 spring, 0.25 summer, 0.5 autumn, 0.75 winter). While a seek runs,
   * the phase it is turning to.
   */
  yearPhase(): number | null;
  /**
   * Turn the year to this phase: the scene runs on unseen (the last frame stays up) or the same place is
   * built at that phase, then the new state dissolves in. Always forward: a phase behind the present is
   * most of a year ahead. No-op without a year. Asked mid-dissolve, it turns once that has landed.
   */
  seekYear(phase: number): void;
  /** From `seekYear` until the turned year has fully dissolved in. */
  readonly seeking: boolean;
  /**
   * This show at another size: a NEW show, built the way Ambient rebuilds its picture at a new pixel size —
   * what a page hands its visitor in place of this one when its box changes (VX-1155). What carries is decided
   * by the engine, the same rule as on the Mac:
   * - the scene this show is on (while one dissolves in by `go` or `restart`, that one), standing at its place
   *   in its year (`yearPhase()` reads the same) and at its hour where it keeps a day of its own (the tea
   *   garden, the valley, the high country);
   * - this show's `speed`, frame rate and dissolve, and its scenes' clock (at another speed than 1× it runs
   *   ahead of the true time: the hour the koi pond's light, the reef's and the city's sky follow).
   * A turn of the year under way (`seeking`) is finished by it: the new show stands at the last phase asked (a
   * season asked while the last turn still dissolves in, not the turn landing), at the middle of a day, with
   * nothing left turning. The new show is not dissolving.
   * Fresh: the seed (random unless given; the same seed, size, box and place make the same scene), the pointer
   * (it has not met the new show), and `keepClear` — the box for the new size, as `createShow` takes it
   * (none unless given). This show is untouched and stays alive until it is destroyed, so a refusal leaves it
   * standing. Throws a RangeError on a side outside `minSide … maxSide`, and an Error on a destroyed show.
   */
  remake(o: {
    width: number;
    height: number;
    keepClear?: KeepClear | null;
    seed?: bigint | number;
  }): AmbientShow;
  /**
   * The box the scenes keep clear of, or null. A fact scenes read WHEN THEY ARE BUILT: the show itself, a
   * `go`, a `restart`, a `seekYear` that builds the scene afresh (the city's). Setting it never moves
   * anything already on screen. A scene that does not care ignores it; today only the city cares: its
   * billboard stands clear of it — lower, or to one side, else on a taller building above the box, and where
   * no whole board fits above it, the frame's top cutting however many of its rows do not (no cap: on the
   * shortest frames only its lower rows show, or none of it). The part of it the picture shows is never under
   * the box. The same seed, size and box always make the same scene. Reads back as the show took it (frozen),
   * or null.
   */
  keepClear: KeepClear | null;
  readonly destroyed: boolean;
  /** Frees the show in the module. Every call after it does nothing. */
  destroy(): void;
}
