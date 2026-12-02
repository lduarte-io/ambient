# The playground page

Ambient's scenes, live, filling a web page: the Mac app's own scene code compiled to WebAssembly
(`Web/dist`, built by `Web/build.sh`; `Web/README.md` says how), with the pointer to play with them,
a strip of every scene, the season glyphs on a scene with a year, and the keys Ambient answers to.
Nothing to install and no framework: a plain HTML page, one stylesheet and one script, all committed.

## Open it

From a clone, serve the repo with any static file server and open the page:

```
python3 -m http.server 8000          # from the repo's root
open http://localhost:8000/Web/playground/
```

(or serve `Web/` and open `/playground/`). The page loads the engine in place from `Web/dist`, the
folder beside its own, so serve a folder that holds both. Opened straight from disk (`file://`) it
shows the opening still and nothing more: browsers do not run a module script from a file address.

The address takes `#<scene>` (the scene to open on, e.g. `#city`), `?title` (the title stays up
through every scene instead of leaving at the first move; any value counts) and `?hour=15` (the
scenes' clock starts at that hour today, so the koi pond, the reef and the city wear that hour's
light). Keys: Space or → the next scene, ← the one before, R the same scene afresh, ↑ ↓ the speed,
1 back to 1×, F fullscreen, G the strip, Esc closes the strip.

The title and the controls are set in IBM Plex Mono and Instrument Serif, fetched from Google Fonts;
offline, or blocked, they fall back to the system's monospace and serif.

## Change it

`playground.json` is the one place to change the page: its title (`"ambient"`), a subtitle, the
scene it opens on, the scenes in play order and their display titles, the frame rate, the pixel
size, optional link pills on a scene, and the address the corner's name links to (`repo`;
`src/config.ts` describes every key). Then:

```
Web/playground/build.sh              # writes index.html and playground.js from their sources
node --test Web/playground/test/     # the page's tests (they also check both files are what the build writes)
```

`build.sh` needs Node 22.18 or later and npm: it bundles the TypeScript with esbuild, a dev-only
tool pinned in `Web/tools/package.json` and installed into `Web/tools/node_modules` on first use;
nothing of it ships with the page. A scene added to the engine (`Web/README.md`, "Adding a scene")
joins the page as one line in `playground.json`'s `scenes`, then `build.sh`.

| file | what |
|---|---|
| `index.html` | the page — BUILT from `src/markup.ts`, `playground.json` and `Web/dist/scenes.json` |
| `playground.js` | the page's script, one ES module — BUILT from `src/` by esbuild; it imports Web/dist's loader at run time |
| `playground.css` | the page's styles |
| `playground.json` | the page's data |
| `src/` | the page's TypeScript: `page.ts` the behaviour, `stage.ts` one live show in its box, `fit.ts` the sizing rule, `title*.ts` the pixel title, `year.ts` seasons and speeds, `keys.ts`, `markup.ts` the HTML, `files.ts` where the engine is |
| `build.sh`, `build.mjs` | the build |
| `test/` | the page's tests: the pure rules, the stage in a fake DOM, the real engine in Node, the built page |

## Where it came from

This page was first built for a personal website, as an Astro page over these same TypeScript
files. They were carried here as they were, so that the two copies stay easy to compare; the
comments inside them still name the site's paths, which map to this folder as follows:

| the site's | here |
|---|---|
| `src/scripts/playground/*.ts` | `src/*.ts` (the site's home-page row, `home.ts`, is not carried) |
| `src/data/playground.json` | `playground.json` |
| `src/data/ambient-scenes.json`, `public/playground/` (the module, the thumbnails) | `Web/dist/` itself, loaded in place |
| `src/pages/playground.astro`, `src/layouts/PlaygroundLayout.astro` | `src/markup.ts` (the markup), `playground.css` (their styles), `src/main.ts` (their script) |
| `scripts/playground*.test.mjs` | `test/` |

What differs from the site's page, on purpose:

- **The engine is Web/dist, loaded in place** (`src/files.ts`, `src/engine.ts`): no copy of the
  module or the loader, and the stills before the show are the engine's own thumbnails.
- **No site furniture**: the title is "ambient", and the page has no link home, no link-preview
  tags and no icon; its one-line description is its own (`src/markup.ts`), not the site's. The
  corner, which on the site was the link home (a star, with the title's name beside it once the
  title had left), is the title's name alone, shown once the title has left, and a quiet link to
  this repo (`playground.json`'s `repo`; without one, the name alone); Esc with nothing open is the
  browser's (on the site it went home). The data file's link pills are empty, as they were on the
  site.
- **No development stand-in in the browser**: the site's dev server could answer with a cheap
  stand-in engine (`?standin`); here the stand-in (`src/standin.ts`) serves the tests alone.
- `src/stage.ts` still listens for the site's page-swap event (`astro:before-swap`); nothing here
  sends it, and it is left so the file stays the site's.
