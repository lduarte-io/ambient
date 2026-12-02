// /playground's title on the stage's own box (VX-1100, ladder round 3, R-RV-6): the box the title is laid out on,
// the title's layout on it, and the box each show keeps clear. Moved out of ./page.ts so that a test runs it
// (scripts/playground-stage.test.mjs, in its fake DOM: ladder round 4, J2): it loads nothing Node cannot, and the
// page hands it what it needs. The one size it reads is the stage's element (`.pg-stage`, the box the Stage reads as
// its host's and fits the show to), never the window's: a phone's browser bar changes the window's height and its
// visual viewport, not the stage's box, so the title does not move over a scene that does not (R-RV-6).

import { fitScene, type Fit } from './fit.ts';
import type { StageBox } from './stage.ts';
import type { TitleLayout } from './title.ts';
import { stageKeepClear, stageTitleBox, type SubtitleLine, type TitleDrawnFor } from './title-pixels.ts';

export interface StageTitleInputs {
  /** the stage's element (`.pg-stage`): the box the Stage fits the show to; before the show, the same element */
  host: Element;
  /** points per scene pixel at 1× (the data's pixelPoints) */
  pixelPoints: number;
  /** the show's fit once there is a show, else null */
  fit: () => Fit | null;
  /** the scene under the title is black and white: pure white ink */
  mono: () => boolean;
  /** the title is over the show (once it has left, no box) */
  up: () => boolean;
  /** the subtitle's line under the title, when there is one */
  subtitle: () => SubtitleLine | null;
}

export function stageTitle(o: StageTitleInputs) {
  // The box the title is laid out on: the stage's own, before the show too, and the screen's pixel ratio now. The
  // title's canvas is placed inside it, its left and top counted from its top left.
  const stageSize = (): StageBox => {
    const r = o.host.getBoundingClientRect();
    return { width: r.width, height: r.height, devicePixelRatio: window.devicePixelRatio || 1 };
  };
  // the scene's pixel the title is drawn at: the show's, else the sizing rule's on the stage's box (before the show)
  const titleK = (box: StageBox) =>
    o.fit()?.k ??
    fitScene({ boxWidth: box.width, boxHeight: box.height, devicePixelRatio: box.devicePixelRatio, pixelPoints: o.pixelPoints }).k;
  return {
    /** What the title would be drawn for now: the scene's pixel, the ink, the stage's box and the pixel ratio. */
    now: (): TitleDrawnFor => {
      const box = stageSize();
      return { k: titleK(box), mono: o.mono(), on: box };
    },
    /** The title's layout for `now` (what ./title.ts draws): the sizing rule's inputs on the stage's box, its ink. */
    layout: (now: TitleDrawnFor): TitleLayout => ({ ...stageTitleBox(now.on!, now.k), mono: now.mono }),
    /** The box the title may occupy (and its subtitle's line, when there is one), in the scene pixels of a show
     *  at `fit` (the largest the sizing rule lets it be: no font needed, so it is right from the first frame);
     *  null once it has left. Laid out on `box`, the stage's box the show is fitted to (the Stage hands it), which is
     *  the box the title is laid out on too (./title-pixels.ts stageKeepClear; ladder round 3, R-RV-6): so it is
     *  where the title is for as long as the show stands, whether a phone's browser bar comes or goes. At the pixel
     *  ratio `box` carries, the one the show was fitted at, never a fresh read of the window's (ladder round 4, J4). */
    keepClear: (fit: Fit, box: StageBox | null) =>
      o.up() ? stageKeepClear(box ?? stageSize(), fit.k, o.subtitle()) : null,
  };
}
