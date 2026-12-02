// /playground: the scene fills the viewport and the visitor plays it.
// Markup: ./markup.ts; styles: ../playground.css. The data: ../playground.json.
//
// - Start scene: the address's #scene when it names one, else `start`. The hash
//   follows the scene on screen (replaceState), so a link to a scene works.
// - The title is there on arrival and leaves (a pixel dissolve) the first time
//   the visitor moves on to another scene; the corner mark then carries it.
//   `/playground?title` keeps it up through every scene instead (for filming:
//   her words, 2026-11-27, "I want the ability to make the words Planet Lillian
//   stay"). It is its own layer over the art, so a scene's dissolve never
//   touches it; it takes each scene's ink once that scene has landed. It is laid
//   out on the stage's own box (`.pg-stage`), the box the show is fitted to, never
//   the window's (VX-1100, ladder round 3, R-RV-6: a phone's browser bar changes
//   the window's height, not the stage's, so the title stays where it is). While
//   it is up, every show is told the box it may occupy (./stage-title.ts, over
//   ./title-pixels.ts stageKeepClear: the title's box on that same stage box, in
//   the show's scene pixels), and the city builds its billboard clear of it
//   (VX-1100, note 6); before the go that makes it leave, the box is let go, so
//   the scene that comes in is built as it always was.
//   (./address.ts reads the address: `?title/` counts, and `?hour=15` pins the
//   scenes' clock.)
// - Controls: previous · the scene's title (opens the strip of every scene) ·
//   next; on a scene with a year, four season glyphs that follow it and turn it.
//   The chrome fades after a few still seconds and returns on any move, touch or
//   key (it stays put under reduced motion).
// - Keys as in Ambient (./keys.ts).
// - Reduced motion or Save-Data: nothing plays until the play control is pressed.
// - No engine (not installed, offline, blocked): the stills stay, and the
//   controls still step through them.

import data from '../playground.json';
import type { AmbientShow, SceneInfo } from './engine-types.ts';
import { titleStays } from './address.ts';
import { startScene, type PlaygroundData } from './config.ts';
import { engineInstalled, loadEngine } from './engine.ts';
import { stillPath } from './files.ts';
import { keyAction, stepScene } from './keys.ts';
import { onDevicePixelRatioChange } from './dpr.ts';
import { Stage } from './stage.ts';
import { stageTitle } from './stage-title.ts';
import { PixelTitle } from './title.ts';
import { titleNeedsRedraw, type SubtitleLine, type TitleDrawnFor } from './title-pixels.ts';
import { seasonAt, seasonPress, speedDown, speedLabel, speedUp } from './year.ts';

const D = data as PlaygroundData;
const IDLE_MS = 3200;

export function initPlayground() {
  const root = document.querySelector<HTMLElement>('[data-pg-stage]');
  if (!root || 'pgInit' in root.dataset) return;
  root.dataset.pgInit = '';

  const $ = <T extends Element = HTMLElement>(sel: string) => document.querySelector<T>(sel);
  const $$ = <T extends Element = HTMLElement>(sel: string) => [...document.querySelectorAll<T>(sel)];
  const body = document.body;
  const still = $<HTMLImageElement>('[data-pg-still]')!;
  const nameBtn = $<HTMLButtonElement>('[data-pg-name]')!;
  const nameText = $('[data-pg-scene-title]')!;
  const speedTag = $('[data-pg-speed]')!;
  const seasons = $('[data-pg-seasons]')!;
  const seasonBtns = $$<HTMLButtonElement>('[data-pg-season]');
  const strip = $('[data-pg-strip]')!;
  const stripItems = $$<HTMLButtonElement>('[data-pg-goto]');
  const corner = $('[data-pg-corner]')!;
  const playBtn = $<HTMLButtonElement>('[data-pg-play]')!;
  const subtitle = $('[data-pg-subtitle]');
  const pills = $$('[data-pill-scene]');
  const titleCanvas = $<HTMLCanvasElement>('[data-pg-title]')!;

  const titles: Record<string, string> = JSON.parse(root.dataset.titles ?? '{}');
  const monoAtBuild = new Set<string>(JSON.parse(root.dataset.mono ?? '[]'));
  const bigStills = new Set<string>(JSON.parse(root.dataset.stills ?? '[]'));
  const stillOf = (s: string) => stillPath(s, bigStills);
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const saveData = (navigator as Navigator & { connection?: { saveData?: boolean } }).connection?.saveData === true;
  const autoplay = !reduce && !saveData;

  let stage: Stage | null = null;
  // the engine's facts per scene, once it has loaded (a seasonal scene's points: where each season
  // reads as itself — ./year.ts); read before the stage exists, since its first frame syncs at once
  let catalog = new Map<string, SceneInfo>();
  const seasonsOf = (name: string | null) => (name ? catalog.get(name)?.seasons : undefined);
  let scene = startScene(location.hash, D);
  const arrivedOn = scene;
  let starting = false;
  // `?title`: the title stays through every scene
  const keepTitle = titleStays(location.search);
  // the scene whose ink the title wears: the one arrived on; a title that stays takes each scene's
  // ink once that scene has fully arrived (never ahead of the picture under it)
  let titleInk = arrivedOn;

  // ---- the title -------------------------------------------------------------
  const title = new PixelTitle(titleCanvas, D.title);
  const isMono = (name: string) => {
    const info = stage?.sceneInfo(name);
    return info ? !info.color : monoAtBuild.has(name);
  };
  // The title on the stage's own box (`.pg-stage`, the element the Stage reads as its host's box and fits the show
  // to; before the show, the same element), never the window's (R-RV-6): ./stage-title.ts, which a test runs.
  const onStage = stageTitle({
    host: root,
    pixelPoints: D.pixelPoints,
    fit: () => stage?.fit ?? null,
    mono: () => isMono(titleInk),
    up: () => titleUp,
    subtitle: () => subtitleLine(),
  });
  let titleDrawnFor: TitleDrawnFor | null = null;
  const drawTitle = () => {
    const now = onStage.now();
    const on = now.on!;
    if (!(on.width > 0 && on.height > 0)) return;
    title.draw(onStage.layout(now));
    titleDrawnFor = now;
  };
  title.ready().then(drawTitle);
  // Before there is a show (the still; no engine; reduced motion before play), the title follows the stage's box
  // itself, drawn again only if that box or the pixel ratio has changed (a resize that leaves the stage's box as
  // it was, a phone's browser bar coming or going, draws nothing). Once the show stands, the stage's own signal
  // draws it (onRefit, below: at every rebuild, and whenever the stage's box has moved half a CSS px from the box
  // it last told of, a new pixel ratio among them), in the same task as the show remade for that box.
  let titleTimer = 0;
  const redrawTitle = () => {
    clearTimeout(titleTimer);
    titleTimer = window.setTimeout(() => {
      if (!stage && titleNeedsRedraw(titleDrawnFor, onStage.now())) drawTitle();
    }, 250);
  };
  window.addEventListener('resize', redrawTitle);
  new ResizeObserver(redrawTitle).observe(root);
  onDevicePixelRatioChange(redrawTitle);
  /** A title that stays puts on `name`'s ink (white on a black-and-white scene), drawn again only if it differs. */
  const titleWears = (name: string) => {
    if (name === titleInk) return;
    titleInk = name;
    if (titleNeedsRedraw(titleDrawnFor, onStage.now())) drawTitle();
  };
  // the title is over the show (it is there on arrival, whether or not its faces have loaded yet)
  let titleUp = D.title.trim().length > 0;
  /** The subtitle's line, read off its element (its margin above it, its box's height, its words' width), for
   *  the box to reach down over it; null without one (the data's `subtitle` empty: no element). */
  const subtitleLine = (): SubtitleLine | null => {
    if (!subtitle || !subtitle.textContent?.trim()) return null;
    const words = document.createRange();
    words.selectNodeContents(subtitle);
    return {
      gap: parseFloat(getComputedStyle(subtitle).marginTop) || 0,
      height: subtitle.getBoundingClientRect().height,
      width: words.getBoundingClientRect().width,
    };
  };
  /** The title is about to leave: the shows stop keeping its box clear (before the scene that makes it
   *  leave is built). */
  const titleLetsGo = () => {
    if (!titleUp) return;
    titleUp = false;
    stage?.refreshKeepClear();
  };
  const titleLeaves = () => {
    titleLetsGo();
    if (title.isGone) return;
    title.leave(reduce);
    subtitle?.classList.add('is-gone');
    corner.classList.add('has-name');
  };

  // ---- the scene on screen ---------------------------------------------------
  const current = () => stage?.show?.scene ?? scene;

  let shown = '';
  const showScene = (name: string) => {
    if (name === shown) return;
    shown = scene = name;
    nameText.textContent = titles[name] ?? name;
    nameBtn.setAttribute('aria-label', `${titles[name] ?? name} — all scenes`);
    for (const b of stripItems) b.setAttribute('aria-current', String(b.dataset.pgGoto === name));
    if (location.hash.slice(1) !== name) history.replaceState(history.state, '', `#${name}`);
    // a title that stays (?title) changes its ink below: with a show, once the scene has landed (sync)
    if (!keepTitle && name !== arrivedOn) titleLeaves();
    if (!stage) {
      // no show (not started, or no engine): the still, and its pills
      still.src = stillOf(name);
      placePills(name);
      if (keepTitle) titleWears(name);
    }
  };

  const go = (name: string): boolean => {
    if (!D.scenes.includes(name)) return false;
    // moving on lets the title go (below, in showScene): its box first, so the scene coming in is built
    // without it — the city as it always was
    const wasUp = titleUp;
    if (!keepTitle && name !== arrivedOn) titleLetsGo();
    if (stage?.show) {
      try {
        stage.show.go(name);
      } catch (err) {
        // a scene the data names but this engine lacks: stay where we are, the title (and its box) with it
        console.warn(`playground: no scene "${name}" in this engine`, err);
        if (wasUp && !titleUp) {
          titleUp = true;
          stage.refreshKeepClear();
        }
        return false;
      }
    }
    showScene(name);
    return true;
  };
  // next and previous pass over a scene the engine lacks; mid-dissolve they do
  // nothing, as Ambient's own next() and previous() (a quick run of Space never
  // builds scene on scene — each build is the page's heaviest moment); a strip
  // pick or a preview's link still goes at once, as Ambient's go(to:) does
  const step = (by: number) => {
    if (stage?.show?.dissolving) return;
    for (let i = 1; i < D.scenes.length; i++) if (go(stepScene(D.scenes, current(), by * i))) return;
  };

  // ---- what follows the show, frame by frame (only touching the DOM on change)
  let pillsFor: string | null = null;
  let seasonal: boolean | null = null;
  let lit = -1;
  let pressed = -1;
  let speedShown = 1;
  /** The link pills on the scene `here` show; the rest fade (none mid-dissolve: here = ''). */
  const placePills = (here: string) => {
    if (here === pillsFor) return;
    pillsFor = here;
    for (const p of pills) {
      const on = p.dataset.pillScene === here;
      if (on) p.hidden = false;
      p.classList.toggle('is-here', on);
      // a pill fading out is no longer a place to tab to
      if (on) {
        p.removeAttribute('tabindex');
        p.removeAttribute('aria-hidden');
      } else {
        p.setAttribute('tabindex', '-1');
        p.setAttribute('aria-hidden', 'true');
      }
    }
  };
  const sync = (show: AmbientShow) => {
    placePills(show.dissolving ? '' : (show.scene ?? ''));
    if (keepTitle && !show.dissolving && show.scene) titleWears(show.scene);
    const yp = show.yearPhase();
    const hasYear = yp !== null;
    if (hasYear !== seasonal) {
      seasonal = hasYear;
      seasons.hidden = !hasYear;
      lit = -1;
    }
    if (yp !== null) {
      const s = seasonAt(yp, seasonsOf(show.scene));
      if (s !== lit) {
        lit = s;
        seasonBtns.forEach((b, i) => b.setAttribute('aria-pressed', String(i === s)));
      }
    }
    if (pressed >= 0 && !show.seeking) {
      seasonBtns[pressed]?.classList.remove('is-seeking');
      pressed = -1;
    }
    if (show.speed !== speedShown) {
      speedShown = show.speed;
      speedTag.textContent = speedLabel(show.speed);
      speedTag.hidden = show.speed === 1;
    }
  };

  // ---- starting the show -----------------------------------------------------
  // A show the engine refused for its size (a RangeError: a window it cannot
  // fill) is tried again at the next resize, so the visit is not stuck on the still.
  let retryTimer = 0;
  const retryOnResize = () => {
    clearTimeout(retryTimer);
    retryTimer = window.setTimeout(() => {
      if (!stage) start();
    }, 250);
  };
  const start = async () => {
    if (stage || starting || !engineInstalled()) return;
    starting = true;
    try {
      const engine = await loadEngine();
      catalog = new Map(engine.scenes.map((s) => [s.name, s]));
      stage = new Stage(engine, {
        host: root,
        scene: current(),
        fps: D.fps,
        pixelPoints: D.pixelPoints,
        touch: 'own',
        label: (s) => titles[s] ?? s,
        onScene: (s: string, _info: SceneInfo | undefined) => showScene(s),
        onFrame: sync,
        // the title follows the stage's own signal: it has remade the show, or its box has moved half a CSS
        // px from the box it last told of, after a resize or when it noticed by itself (VX-1100: in her
        // Firefox the title, too, stayed at an older window's size); the show is then handed the title's
        // box on that box, so a scene built later in it keeps the title's box as it now is (ladder round 4, J1)
        onRefit: () => {
          drawTitle();
          stage?.refreshKeepClear();
        },
        // the title's box, for each show the stage makes (the first, and each one remade at a new size)
        keepClear: onStage.keepClear,
      });
      stage.play();
      playBtn.hidden = true;
      window.removeEventListener('resize', retryOnResize);
      // the show's pixel can be smaller than the one the title was drawn at (a short window), and the
      // engine knows the scene's ink
      if (titleNeedsRedraw(titleDrawnFor, onStage.now())) drawTitle();
    } catch (err) {
      console.warn('playground: no engine — the stills stay', err);
      playBtn.hidden = autoplay; // under reduced motion, the control stays to try again
      if (err instanceof RangeError) window.addEventListener('resize', retryOnResize);
    } finally {
      starting = false;
    }
  };

  showScene(scene);
  still.src = stillOf(scene);
  if (autoplay) start();
  else if (engineInstalled()) playBtn.hidden = false;
  playBtn.addEventListener('click', () => start());

  // ---- the controls ------------------------------------------------------------
  $('[data-pg-prev]')!.addEventListener('click', () => step(-1));
  $('[data-pg-next]')!.addEventListener('click', () => step(1));
  seasonBtns.forEach((b, i) =>
    b.addEventListener('click', () => {
      const show = stage?.show;
      if (!show) return;
      // the scene's own point for that season; null: no year, or the year already reads as that season
      const target = seasonPress(show.yearPhase(), i, seasonsOf(show.scene));
      if (target === null) return;
      show.seekYear(target);
      if (pressed >= 0) seasonBtns[pressed].classList.remove('is-seeking');
      pressed = i;
      b.classList.add('is-seeking');
    }),
  );

  // ---- the strip of every scene ----------------------------------------------
  const stripOpen = () => !strip.hidden;
  const openStrip = () => {
    strip.hidden = false;
    nameBtn.setAttribute('aria-expanded', 'true');
    (stripItems.find((b) => b.dataset.pgGoto === current()) ?? stripItems[0])?.focus();
    wake();
  };
  const closeStrip = () => {
    if (strip.hidden) return;
    const hadFocus = strip.contains(document.activeElement);
    strip.hidden = true;
    nameBtn.setAttribute('aria-expanded', 'false');
    if (hadFocus) nameBtn.focus();
  };
  nameBtn.addEventListener('click', () => (stripOpen() ? closeStrip() : openStrip()));
  for (const b of stripItems) {
    b.addEventListener('click', () => {
      go(b.dataset.pgGoto!);
      closeStrip();
    });
  }
  root.addEventListener('pointerdown', () => closeStrip());

  // ---- the address -------------------------------------------------------------
  window.addEventListener('hashchange', () => {
    const want = startScene(location.hash, D);
    if (want !== current()) go(want);
  });

  // ---- keys ----------------------------------------------------------------------
  document.addEventListener('keydown', (e) => {
    const action = keyAction(e);
    if (!action) return;
    const target = e.target as HTMLElement | null;
    // her words: "space to go next" — everywhere but the strip, where Space
    // picks the focused scene; a link keeps its own keys
    if (e.key === ' ' && target?.closest('[data-pg-strip], a')) return;
    if (stripOpen() && action !== 'escape' && action !== 'strip') {
      if (action === 'next' || action === 'previous') {
        e.preventDefault();
        const i = stripItems.indexOf(document.activeElement as HTMLButtonElement);
        const n = stripItems.length;
        stripItems[(((i < 0 ? 0 : i + (action === 'next' ? 1 : -1)) % n) + n) % n]?.focus();
      }
      return;
    }
    const show = stage?.show;
    switch (action) {
      case 'next':
        step(1);
        break;
      case 'previous':
        step(-1);
        break;
      case 'restart':
        show?.restart();
        break;
      case 'faster':
        if (show) show.speed = speedUp(show.speed);
        break;
      case 'slower':
        if (show) show.speed = speedDown(show.speed);
        break;
      case 'normalSpeed':
        if (show) show.speed = 1;
        break;
      case 'fullscreen':
        if (document.fullscreenElement) document.exitFullscreen?.().catch(() => {});
        else document.documentElement.requestFullscreen?.().catch(() => {});
        break;
      case 'strip':
        stripOpen() ? closeStrip() : openStrip();
        break;
      case 'escape':
        // the strip closes; with nothing open, Esc is the browser's (it leaves fullscreen). (On the site this
        // page came from, it went home: this page has no home to go to.)
        if (stripOpen()) closeStrip();
        else return;
        break;
    }
    e.preventDefault();
    if (action === 'faster' || action === 'slower' || action === 'normalSpeed') {
      if (show) sync(show);
    }
  });

  // ---- the chrome fades when nothing moves -----------------------------------
  let idleTimer = 0;
  let overChrome = false;
  const chrome = $$('[data-chrome]');
  for (const el of chrome) {
    el.addEventListener('pointerenter', () => (overChrome = true));
    el.addEventListener('pointerleave', () => (overChrome = false));
  }
  const sleep = () => {
    // the keyboard's place in the controls keeps them up; a mouse click's leftover focus doesn't
    const focused = document.activeElement;
    const focusInChrome =
      !!focused?.matches(':focus-visible') && (chrome.some((el) => el.contains(focused)) || strip.contains(focused));
    if (stripOpen() || overChrome || focusInChrome || !playBtn.hidden) return wake();
    body.classList.add('pg-idle');
  };
  function wake() {
    body.classList.remove('pg-idle');
    clearTimeout(idleTimer);
    if (!reduce) idleTimer = window.setTimeout(sleep, IDLE_MS);
  }
  for (const type of ['pointermove', 'pointerdown', 'keydown', 'focusin']) {
    document.addEventListener(type, wake, { passive: true });
  }
  wake();
}
