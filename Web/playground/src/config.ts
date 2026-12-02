// The playground's data (Web/playground/playground.json), read the same way at
// build time (the page's markup, ./markup.ts) and in the browser. Pure
// (Web/playground/test/playground.test.mjs).
//
// Web/playground/playground.json — the one place to change the playground (then
// Web/playground/build.sh writes the page from it):
//   title      the words over the art ("ambient"), drawn on a pixel grid
//              (./title-pixels.ts)
//   subtitle   small words under the title; "" = none
//   start      the scene the page opens on (a link's #scene wins)
//   fps        how often a show paints (30: the most Ambient's own setting
//              allows; the Mac's default is 12)
//   pixelPoints  points per scene pixel (3, Ambient's)
//   scenes     the scenes, in play order. Adding one is one line here; its
//              thumbnail is the engine's own (Web/dist/thumbs/<scene>.png)
//   titles     optional { "<scene>": "<title>" } to rename a scene; without
//              one, the engine's own title (Web/dist/scenes.json), else
//              Ambient's rule ("koi-ripple" → "Koi ripple")
//   links      small link pills on the art: { scene, label, href, x, y } —
//              shown only on that scene, at x, y as fractions of the picture
//              (0,0 top left); "portrait": { "x": …, "y": … } is the place on
//              a tall screen (taller than 3:2 — a phone held upright), where a
//              scene composes differently. `"links": []` takes every one away,
//              markup and all.
//   repo       optional: the address the corner's name links to once the title
//              has left (this repo's home); without it the corner is the name
//              alone, no link
//   homeLine, homePond  optional, and not read here: the home page's row on the
//              site this page came from (its words, and the scene in its window).

export interface LinkPlace {
  x: number;
  y: number;
}

export interface PlaygroundLink extends LinkPlace {
  scene: string;
  label: string;
  href: string;
  portrait?: LinkPlace;
}

export interface PlaygroundData {
  title: string;
  subtitle?: string;
  homeLine?: string;
  start: string;
  homePond?: string;
  fps: number;
  pixelPoints: number;
  scenes: string[];
  titles?: Record<string, string>;
  links?: PlaygroundLink[];
  repo?: string;
}

/** Ambient's default title rule: "koi-ripple" → "Koi ripple". */
export function defaultTitle(name: string): string {
  const spaced = name.replace(/-/g, ' ');
  return spaced ? spaced[0].toUpperCase() + spaced.slice(1) : spaced;
}

export type TitleSource = { name: string; title: string }[] | null | undefined;

/** A scene's title: the data's override, else the engine's, else Ambient's rule. */
export function sceneTitle(name: string, data: Pick<PlaygroundData, 'titles'>, engine?: TitleSource): string {
  const own = data.titles?.[name];
  if (typeof own === 'string' && own.trim()) return own.trim();
  const fromEngine = engine?.find((s) => s.name === name)?.title;
  if (typeof fromEngine === 'string' && fromEngine.trim()) return fromEngine.trim();
  return defaultTitle(name);
}

/** The engine's scenes.json, whichever shape it ships in (a list, or { scenes: [...] }). */
export function engineSceneList(json: unknown): { name: string; title: string }[] | null {
  const list = Array.isArray(json) ? json : (json as { scenes?: unknown } | null)?.scenes;
  if (!Array.isArray(list)) return null;
  return list.filter((s) => s && typeof s.name === 'string');
}

/** The scene /playground opens on: the link's #scene when it names one, else `start`.
 *  A malformed # (`#%`, a cut-off escape) never throws: it names no scene. */
export function startScene(hash: string, data: Pick<PlaygroundData, 'scenes' | 'start'>): string {
  const raw = hash.replace(/^#/, '');
  let wanted = raw;
  try {
    wanted = decodeURIComponent(raw);
  } catch {
    /* the raw text, which names no scene */
  }
  wanted = wanted.trim();
  if (wanted && data.scenes.includes(wanted)) return wanted;
  return data.scenes.includes(data.start) ? data.start : data.scenes[0];
}

/** The links that will be drawn: complete ones on a scene the playground plays. */
export function usableLinks(data: Pick<PlaygroundData, 'links' | 'scenes'>): PlaygroundLink[] {
  const ok = (p: unknown): p is LinkPlace =>
    !!p && Number.isFinite((p as LinkPlace).x) && Number.isFinite((p as LinkPlace).y);
  return (data.links ?? []).filter(
    (l) =>
      l &&
      data.scenes.includes(l.scene) &&
      typeof l.label === 'string' &&
      l.label.trim() !== '' &&
      typeof l.href === 'string' &&
      l.href.trim() !== '' &&
      ok(l),
  );
}

const esc = (s: string) =>
  s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!);

const pct = (v: number) => `${Math.round(Math.min(1, Math.max(0, v)) * 10000) / 100}%`;

/**
 * The pills' whole markup: the links and the one style block they need, or ""
 * when there are none — so `"links": []` leaves no trace in the page (pinned by
 * scripts/playground.test.mjs). Hidden until their scene is on screen
 * (src/scripts/playground/page.ts shows them).
 */
export function linksMarkup(links: PlaygroundLink[]): string {
  if (links.length === 0) return '';
  const pills = links
    .map((l) => {
      const p = l.portrait ?? l;
      const style = `--x:${pct(l.x)};--y:${pct(l.y)};--px:${pct(p.x)};--py:${pct(p.y)}`;
      return `<a class="pg-pill" href="${esc(l.href)}" data-pill-scene="${esc(l.scene)}" style="${style}" hidden>${esc(l.label)}</a>`;
    })
    .join('');
  return `<style>${PILL_CSS}</style><div class="pg-pills">${pills}</div>`;
}

const PILL_CSS = `
.pg-pills{position:absolute;inset:0;pointer-events:none;z-index:3}
.pg-pill{position:absolute;left:var(--x);top:var(--y);transform:translate(-50%,-50%);
pointer-events:auto;font:500 11px/1 var(--pg-mono);letter-spacing:.04em;color:#f4efe1;
text-decoration:none;white-space:nowrap;padding:6px 11px 6px;border-radius:999px;
background:rgba(10,14,24,.62);border:1px solid rgba(244,239,225,.38);
box-shadow:0 1px 0 rgba(0,0,0,.35);opacity:0;transition:opacity .5s ease,background .15s,border-color .15s;
animation:pg-bob 3.6s ease-in-out infinite}
.pg-pill.is-here{opacity:1}
.pg-pill:not(.is-here){pointer-events:none}
.pg-pill:hover{background:rgba(10,14,24,.85);border-color:rgba(244,239,225,.75)}
.pg-pill:focus-visible{outline:2px solid #f4efe1;outline-offset:3px}
@media (max-aspect-ratio:2/3){.pg-pill{left:var(--px);top:var(--py)}}
@keyframes pg-bob{50%{transform:translate(-50%,calc(-50% - 2px))}}
@media (prefers-reduced-motion:reduce){.pg-pill{animation:none;transition:none}}
`.replace(/\n/g, '');
