// The page's markup: Web/playground/index.html, written by Web/playground/build.sh from this
// function (in Node, which strips the types itself), and checked by the tests to be exactly
// what it gives. On the site this page came from it was the Astro page (playground.astro) and
// its bare layout: what their frontmatter computed at build time — the scenes' titles, the
// black-and-white scenes, the larger stills, the scene the page opens on, the link pills, the
// title's words for the corner, the glyphs' paths — and the HTML they rendered, element for
// element. What differs, on purpose: the head carries no site furniture (its description,
// link-preview tags, icon and generator), the files are the repo's (./files.ts: the engine and
// its thumbnails are Web/dist), and the corner is the title's name, a quiet link to the repo
// (the data's `repo`; the name alone without one), not a link home with a star (this page has no
// home). Behaviour: ./page.ts. Styles: ../playground.css. The data: ../playground.json.

import { engineSceneList, linksMarkup, sceneTitle, startScene, usableLinks, type PlaygroundData } from './config.ts';
import { stillPath, thumbPath } from './files.ts';
import { GLYPHS, glyphPath, glyphSize, type GlyphName } from './glyphs.ts';
import { titleRuns } from './title-pixels.ts';

export interface PageInput {
  /** the data file (../playground.json) */
  data: PlaygroundData;
  /** the engine's catalog (Web/dist/scenes.json): the scenes' own titles, and which are black and white */
  engineScenes: unknown;
  /** the scenes with a larger still beside the page (`<scene>-still.png`); none ship */
  bigStills?: readonly string[];
}

/** Text or an attribute's value, escaped as Astro escaped them. */
const esc = (s: string) =>
  s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!);

const SEASON_GLYPHS: GlyphName[] = ['spring', 'summer', 'autumn', 'winter'];

/** One of the page's pixel glyphs as inline SVG, `scale` CSS px a cell. */
function glyphSvg(name: GlyphName, scale: number): string {
  const rows = GLYPHS[name];
  const { width, height } = glyphSize(rows);
  return (
    `<svg viewBox="0 0 ${width} ${height}" width="${width * scale}" height="${height * scale}" shape-rendering="crispEdges" aria-hidden="true">` +
    `<path d="${glyphPath(rows)}" fill="currentColor"></path></svg>`
  );
}

/** The whole page, index.html's text. */
export function pageHtml({ data: D, engineScenes: engineJson, bigStills: big = [] }: PageInput): string {
  const engineScenes = engineSceneList(engineJson);
  const titles = Object.fromEntries(D.scenes.map((s) => [s, sceneTitle(s, D, engineScenes)]));
  const mono = ((engineScenes as { name: string; color?: boolean }[] | null) ?? [])
    .filter((s) => s.color === false && D.scenes.includes(s.name))
    .map((s) => s.name);
  const first = startScene('', D);
  const bigStills = big.filter((s) => D.scenes.includes(s));
  const pills = linksMarkup(usableLinks(D));
  const runs = titleRuns(D.title);
  const subtitle = (D.subtitle ?? '').trim();
  const title = D.title.trim();

  const corner = runs.map((r) => (r.italic ? `<i>${esc(r.text)}</i>` : esc(r.text))).join('');
  const repo = (D.repo ?? '').trim();
  const seasons = SEASON_GLYPHS.map(
    (name, i) =>
      `        <button class="pg-btn pg-season" type="button" data-pg-season="${i}" aria-pressed="false" aria-label="${name}">\n` +
      `          ${glyphSvg(name, 2)}\n` +
      `        </button>`,
  ).join('\n');
  const strip = D.scenes
    .map(
      (s) =>
        `      <button class="pg-goto" type="button" data-pg-goto="${esc(s)}" aria-current="${String(s === first)}">\n` +
        `        <img src="${esc(thumbPath(s))}" alt="" width="288" height="187" loading="lazy" decoding="async" />\n` +
        `        <span>${esc(titles[s])}</span>\n` +
        `      </button>`,
    )
    .join('\n');

  return `<!doctype html>
<!-- Web/playground/index.html — BUILT by Web/playground/build.sh from src/markup.ts and playground.json: edit those, then run it. -->
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
    <meta name="description" content="Ambient's scenes, live in the browser: the Mac app's own scene code, compiled to WebAssembly, filling the page." />
    <meta name="theme-color" content="#000000" />
    <meta name="color-scheme" content="dark" />
    <link rel="preconnect" href="https://fonts.googleapis.com" />
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin />
    <!-- two families from Google Fonts (the title wants Instrument Serif's italic too); without them, offline or
         blocked, the page falls back to the system's monospace and serif -->
    <link
      href="https://fonts.googleapis.com/css2?family=IBM+Plex+Mono:wght@400;500&family=Instrument+Serif:ital@0;1&display=swap"
      rel="stylesheet"
    />
    <link rel="icon" href="data:," />
    <link rel="stylesheet" href="playground.css" />
    <title>${esc(title)}</title>
    <script type="module" src="playground.js"></script>
  </head>
  <body>
    <div
      class="pg-stage"
      data-pg-stage
      data-titles="${esc(JSON.stringify(titles))}"
      data-mono="${esc(JSON.stringify(mono))}"
      data-stills="${esc(JSON.stringify(bigStills))}"
    >
      <img
        class="pg-still"
        data-pg-still
        src="${esc(stillPath(first, new Set(bigStills)))}"
        alt=""
        width="288"
        height="187"
        decoding="async"
        fetchpriority="high"
      />
      <h1 class="pg-sr">${esc(title)}</h1>
      <canvas class="pg-title" data-pg-title aria-hidden="true" width="1" height="1"></canvas>${
        subtitle ? `\n      <p class="pg-subtitle" data-pg-subtitle>${esc(subtitle)}</p>` : ''
      }${pills ? `\n      ${pills}` : ''}
    </div>

    ${
      repo
        ? `<a class="pg-corner" href="${esc(repo)}" data-chrome data-pg-corner aria-label="the source, on GitHub">\n` +
          `      <span class="pg-corner-name" aria-hidden="true">${corner}</span>\n` +
          `    </a>`
        : `<div class="pg-corner" data-chrome data-pg-corner aria-hidden="true">\n` +
          `      <span class="pg-corner-name">${corner}</span>\n` +
          `    </div>`
    }

    <div class="pg-controls" data-chrome role="toolbar" aria-label="scenes">
      <button class="pg-btn pg-arrow" type="button" data-pg-prev aria-label="previous scene">
        ${glyphSvg('previous', 2)}
      </button>
      <button
        class="pg-btn pg-name"
        type="button"
        data-pg-name
        aria-haspopup="true"
        aria-expanded="false"
        aria-controls="pg-strip"
        aria-label="${esc(`${titles[first]} — all scenes`)}"
      >
        <span data-pg-scene-title>${esc(titles[first])}</span>
        <span class="pg-speed" data-pg-speed hidden>1×</span>
      </button>
      <button class="pg-btn pg-arrow" type="button" data-pg-next aria-label="next scene">
        ${glyphSvg('next', 2)}
      </button>
      <kbd class="pg-kbd" aria-hidden="true">space</kbd>
      <div class="pg-seasons" data-pg-seasons role="group" aria-label="seasons" hidden>
${seasons}
      </div>
    </div>

    <div id="pg-strip" class="pg-strip" data-pg-strip role="group" aria-label="all scenes" hidden>
${strip}
    </div>

    <button class="pg-play" type="button" data-pg-play aria-label="play" hidden>
      ${glyphSvg('next', 3)}
    </button>
  </body>
</html>
`;
}
