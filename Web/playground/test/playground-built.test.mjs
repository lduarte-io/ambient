// The playground page as built (VX-1099; carried from the site with the page, VX-1140):  node --test Web/playground/test/
//
// Her words (2026-11-27), on the links on the art: "make sure this piece is removeable".
//
// Reads the built page as committed: Web/playground/index.html, its stylesheet playground.css and its
// script playground.js (Web/playground/build.sh writes the two built files; a clone serves them as they
// are). On the site this file read the site's build (dist/client) and also held its home page's row, its
// sitemap and its cache headers, which are the site's and not carried. In their place: the committed
// files are exactly what the build writes; every file the page names is there, beside it or in Web/dist;
// and the page carries no copy of the engine.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const read = (file) => readFileSync(join(ROOT, file), 'utf8');
const data = JSON.parse(read('playground.json'));
const tags = (html, re) => [...html.matchAll(re)].map((m) => m[0]);
const html = read('index.html');
const css = read('playground.css');
const js = read('playground.js');
const build = await import(pathToFileURL(join(ROOT, 'build.mjs')).href);

// Her words (2026-11-27): "links should just be removed from the different
// scenes." The data holds none, and then the page holds no trace of a pill.
test('/playground: with no links in the data, no pill and no pill style anywhere in the page', (t) => {
  if ((data.links ?? []).length > 0) return t.skip('the data has links: the test below renders the page without them');
  assert.doesNotMatch(html, /pg-pill|data-pill-scene|pg-bob/);
  assert.doesNotMatch(css, /pg-pill/, 'playground.css');
});

test('/playground: charset first, the stage, the controls, the strip and the pills', () => {
  assert.match(html.slice(0, 1024), /<meta charset="UTF-8"/i);
  assert.match(html, /data-pg-stage/);
  assert.ok(html.includes(`<h1 class="pg-sr">${data.title}</h1>`), 'the title, for a screen reader');
  for (const hook of ['data-pg-prev', 'data-pg-next', 'data-pg-name', 'data-pg-seasons', 'data-pg-corner', 'data-pg-play']) {
    assert.match(html, new RegExp(hook), hook);
  }
  assert.equal(tags(html, /data-pg-season="\d"/g).length, 4, 'four season glyphs');
  assert.deepEqual(
    tags(html, /data-pg-goto="[^"]+"/g).map((t) => t.split('"')[1]),
    data.scenes,
    'the strip: every scene, in play order',
  );
  const pills = tags(html, /<a class="pg-pill"[^>]*>[^<]*<\/a>/g);
  assert.equal(pills.length, data.links.length, 'a pill per link');
  for (const l of data.links) {
    assert.ok(pills.some((p) => p.includes(`href="${l.href}"`) && p.includes(`data-pill-scene="${l.scene}"`)), `${l.label} on ${l.scene}`);
  }
  // the bare layout: no top nav, no sky, no sparkle cursor, no footer
  assert.doesNotMatch(html, /class="topnav"|id="sky-canvas"|id="cursor-root"|<footer/);
  // and nothing of the site it came from: no link home, no site name, no link-preview tags
  assert.doesNotMatch(html, /href="\/"|stargazing|og:|twitter:/);
});

// The corner (VX-1140, her ruling on the flags F2 and F3): once the title has left, its name in the corner
// is a quiet link to the repo, the data's `repo` — and no pill on the art. Without a `repo` the corner is
// the name alone, as the page was first carried.
test('the corner: the title\'s name, a link to the data\'s repo; the name alone without one', async () => {
  assert.match(data.repo ?? '', /^https:\/\/\S+$/, 'the data names the repo by an https address');
  const corners = tags(html, /<(?:a|div) class="pg-corner"[^>]*>/g);
  assert.equal(corners.length, 1, 'one corner');
  assert.ok(corners[0].startsWith('<a ') && corners[0].includes(`href="${data.repo}"`), `a link to ${data.repo}`);
  assert.match(corners[0], /\bdata-pg-corner\b/, 'the hook page.ts shows it by');
  assert.match(css, /\.pg-corner:hover\s*\{/, 'quiet: no underline, a dim ground under the pointer');
  const { pageHtml } = await import(pathToFileURL(join(ROOT, 'src/markup.ts')).href);
  const engineScenes = JSON.parse(readFileSync(join(ROOT, '../dist/scenes.json'), 'utf8'));
  const bare = pageHtml({ data: { ...data, repo: undefined }, engineScenes });
  const bareCorners = tags(bare, /<(?:a|div) class="pg-corner"[^>]*>/g);
  assert.ok(bareCorners.length === 1 && bareCorners[0].startsWith('<div '), 'without a repo: the name alone');
  assert.ok(!bare.includes(data.repo), 'and no address anywhere');
});

// Her words (2026-11-28): "when I resize my browser window (i'm on firefox), sometimes the resized
// browser window shows different art underneath." The still under the canvas stayed the scene she
// arrived on (page.ts sets it only before a show), so any strip the canvas left uncovered showed another
// scene's art. Once the show is live, the still goes (after the canvas's own fade in): what could ever
// show under the canvas is the stage's black.
test('/playground: once the show is live, the still under it is hidden (never another scene\'s art)', () => {
  const rule = css.match(/\.pg-stage\[data-live\]\s*\.pg-still\s*\{([^}]*)\}/)?.[1] ?? '';
  assert.match(rule, /visibility:\s*hidden/, 'the live stage hides its still');
  assert.match(rule, /transition:\s*visibility\s+0s\s+(linear\s+)?\.?0?\.35s/, 'once the canvas has faded in (0.35 s)');
  assert.match(css, /\.pg-stage\[data-live\]\s*\.pg-canvas\s*\{[^}]*opacity:\s*1/, 'the canvas it fades in over');
});

// VX-1100 (the page's chrome on a phone): the controls' larger touch size keyed on the width alone, so a
// phone held sideways (844 × 390) got the desktop's 28 × 28 buttons. A finger is a coarse pointer whatever
// the width: a 44 px tall target there, upright or sideways.
test('/playground: on a touch screen the controls are a finger\'s height, upright or sideways', () => {
  const block = css.match(/@media\s*\(\s*pointer\s*:\s*coarse\s*\)\s*\{((?:[^{}]*\{[^}]*\})*)[^{}]*\}/)?.[1] ?? '';
  const btn = block.match(/\.pg-btn\s*\{([^}]*)\}/)?.[1] ?? '';
  assert.match(btn, /height:\s*44px/, 'a 44 px tall button wherever the pointer is coarse');
});

// VX-1100 (R-U3-5): on a phone held upright the scene's name was cut ("japanese garden" read "japanese" at
// 360 wide): previous, the name, next and four season glyphs shared one row of finger-sized controls, and
// the name was capped at 40 % of the width. There the season glyphs now take a row of their own above the
// name's row, the name is not capped, and the strip opens above the taller bar.
test("/playground: on a phone held upright the season glyphs take a row of their own and the scene's name is not capped", () => {
  const block = css.match(/@media\s*\(\s*pointer\s*:\s*coarse\s*\)\s*and\s*\(\s*(?:max-width\s*:\s*600px|width\s*<=\s*600px)\s*\)\s*\{((?:[^{}]*\{[^}]*\})*)[^{}]*\}/)?.[1] ?? '';
  const rule = (sel) => block.match(new RegExp(`(?:^|[}\\s])${sel}\\s*\\{([^}]*)\\}`))?.[1] ?? '';
  assert.match(rule('\\.pg-controls'), /flex-wrap:\s*wrap/, 'the bar wraps');
  const seasons = rule('\\.pg-seasons');
  assert.match(seasons, /order:\s*-1/, 'the season glyphs first');
  assert.match(seasons, /flex:\s*0 0 100%/, 'on a row of their own');
  assert.match(rule('\\.pg-name \\[data-pg-scene-title\\]'), /max-width:\s*none/, 'the name not capped');
  assert.match(block, /:has\(\.pg-seasons:not\(\[hidden\]\)\)\s*\.pg-strip\s*\{[^}]*bottom:/, 'the strip above the taller bar');
});

test('the page\'s script carries no stand-in engine', () => {
  assert.doesNotMatch(js, /stand-in|createStandInEngine/);
});

// The engine is Web/dist, the repo's one copy (src/files.ts): the page loads its loader and module from there
// at run time, and keeps no copy of either.
test('the page carries no copy of the engine: it loads Web/dist\'s own loader and module', () => {
  const here = readdirSync(ROOT);
  assert.deepEqual(here.filter((f) => /\.wasm$|^ambient-engine/.test(f)), [], 'no module or loader beside the page');
  assert.doesNotMatch(js, /instantiateStreaming|wasi_snapshot_preview1/, "the loader's code is not in the page's script");
  assert.match(js, /ENGINE = "\.\.\/dist\/"/, 'the engine is ../dist/ from the page');
  assert.match(js, /await import\(engineFile\("ambient-engine\.js"\)\)/, "the loader imported from there at run time");
  assert.match(js, /fetch\(engineFile\("ambient\.wasm"\)\)/, 'the module fetched from there');
});

// A clone serves the page as committed, from the repo's root or from Web/: every file it names is there.
test('every file the page names is there: beside it, or in Web/dist', () => {
  const at = pathToFileURL(join(ROOT, 'index.html'));
  const named = [
    ...tags(html, /<(?:img|script)\b[^>]*\bsrc="([^"]+)"/g).map((t) => t.match(/src="([^"]+)"/)[1]),
    ...tags(html, /<link\b[^>]*\brel="stylesheet"[^>]*>/g).map((t) => t.match(/href="([^"]+)"/)[1]),
    '../dist/ambient-engine.js',
    '../dist/ambient.wasm',
  ].filter((u) => !/^https?:/.test(u));
  assert.ok(named.length >= data.scenes.length + 4, `${named.length} files named`);
  for (const u of named) assert.ok(existsSync(fileURLToPath(new URL(u, at))), `${u} (from Web/playground/)`);
  for (const s of data.scenes) assert.ok(html.includes(`src="../dist/thumbs/${s}.png"`), `${s}: its thumbnail in the strip`);
});

test('index.html is exactly what the build writes (src/markup.ts over playground.json and Web/dist/scenes.json)', async () => {
  assert.equal(html, await build.buildHtml(), 'run Web/playground/build.sh');
});

const esbuild = build.esbuildOrNull();
test(
  'playground.js is exactly what the build writes (esbuild, pinned in Web/tools/package.json)',
  { skip: esbuild ? false : 'esbuild is not installed in Web/tools/node_modules (Web/playground/build.sh installs it)' },
  async () => {
    assert.equal(esbuild.version, JSON.parse(readFileSync(join(ROOT, '../tools/package.json'), 'utf8')).devDependencies.esbuild, 'the pinned version');
    assert.equal(js, await build.buildJs(esbuild), 'run Web/playground/build.sh');
  },
);

// ---------------------------------------------------------------------------
// "make sure this piece is removeable": the page rendered with the other answer.
// The data has links: render without them, and no pill is left. The data has
// none (her look, 2026-11-27): render with one, and the dormant pill code
// still draws it — so the code is not left to rot unseen. (On the site this
// built a second copy of the site; here the markup is one function.)

const hasLinks = (data.links ?? []).length > 0;
const FIXTURE = { scene: data.scenes[0], label: 'a test link ↗', href: '/a-test-link', x: 0.5, y: 0.5 };
test(
  hasLinks
    ? '"links": [] takes every pill away: no pill markup, no pill style, anywhere in the page'
    : 'a link in the data is drawn as a pill on its scene (the pill code, dormant while the data has none)',
  async () => {
    const { pageHtml } = await import(pathToFileURL(join(ROOT, 'src/markup.ts')).href);
    const engineScenes = JSON.parse(readFileSync(join(ROOT, '../dist/scenes.json'), 'utf8'));
    const other = pageHtml({ data: { ...data, links: hasLinks ? [] : [FIXTURE] }, engineScenes });
    assert.match(other, /data-pg-stage/, 'the page is otherwise whole');
    if (hasLinks) {
      assert.doesNotMatch(other, /pg-pill|data-pill-scene|pg-bob/, 'no pill, no pill style');
      for (const l of data.links) assert.ok(!other.includes(l.label), `nothing of "${l.label}"`);
    } else {
      const pills = tags(other, /<a class="pg-pill"[^>]*>[^<]*<\/a>/g);
      assert.equal(pills.length, 1, 'the one pill');
      assert.ok(pills[0].includes(`href="${FIXTURE.href}"`) && pills[0].includes(`data-pill-scene="${FIXTURE.scene}"`));
      assert.ok(pills[0].includes(FIXTURE.label), 'its words');
      assert.match(pills[0], /\bhidden\b/, 'hidden until its scene is on screen');
      assert.match(other, /\.pg-pill\{/, 'and the style it needs');
    }
  },
);
