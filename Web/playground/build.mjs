// node Web/playground/build.mjs [--check] — what Web/playground/build.sh runs (see there).
//
// Writes the playground page's two built files, both committed:
//   index.html     src/markup.ts's pageHtml over playground.json, the engine's catalog
//                  (Web/dist/scenes.json) and any larger stills beside the page
//   playground.js  src/main.ts and everything it imports, as one ES module (esbuild, pinned in
//                  Web/tools/package.json). The engine is not in it: the page loads Web/dist's own
//                  loader and module at run time (src/engine.ts).
// With --check it writes nothing and fails, naming the file, if either committed file is not
// exactly what it would write.
//
// Node 22.18 or later: it imports src/markup.ts directly (Node strips the types itself).

import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const TOOLS = join(HERE, '..', 'tools');
const DIST = join(HERE, '..', 'dist');

/** The page's HTML, from its sources. Needs nothing installed. */
export async function buildHtml() {
  const { pageHtml } = await import(new URL('./src/markup.ts', import.meta.url).href);
  const data = JSON.parse(readFileSync(join(HERE, 'playground.json'), 'utf8'));
  const engineScenes = JSON.parse(readFileSync(join(DIST, 'scenes.json'), 'utf8'));
  const bigStills = readdirSync(HERE)
    .map((f) => f.match(/^(.+)-still\.png$/)?.[1])
    .filter(Boolean)
    .sort();
  return pageHtml({ data, engineScenes, bigStills });
}

/** esbuild from Web/tools/node_modules, or null when it is not installed there. */
export function esbuildOrNull() {
  try {
    return createRequire(join(TOOLS, 'package.json'))('esbuild');
  } catch {
    return null;
  }
}

export const BANNER =
  '// Web/playground/playground.js — BUILT by Web/playground/build.sh from src/ (esbuild): edit src/, then run it.';

/** The page's script, from its sources: one ES module. */
export async function buildJs(esbuild) {
  const out = await esbuild.build({
    absWorkingDir: HERE, // the bundle's path comments read src/…, wherever the build runs from
    entryPoints: ['src/main.ts'],
    bundle: true,
    format: 'esm',
    platform: 'browser',
    target: 'es2022',
    charset: 'utf8',
    banner: { js: BANNER },
    write: false,
    logLevel: 'warning',
  });
  return out.outputFiles[0].text;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const check = process.argv.includes('--check');
  const esbuild = esbuildOrNull();
  if (!esbuild) {
    console.error('build.mjs: esbuild is not installed in Web/tools/node_modules — run Web/playground/build.sh, which installs it');
    process.exit(1);
  }
  const files = { 'index.html': await buildHtml(), 'playground.js': await buildJs(esbuild) };
  let stale = 0;
  for (const [name, text] of Object.entries(files)) {
    const path = join(HERE, name);
    if (check) {
      let now = null;
      try {
        now = readFileSync(path, 'utf8');
      } catch {}
      if (now !== text) {
        console.error(`build.mjs --check: Web/playground/${name} is not what the build writes (run Web/playground/build.sh)`);
        stale++;
      }
    } else {
      writeFileSync(path, text);
      console.log(`Web/playground/${name}: ${(Buffer.byteLength(text) / 1024).toFixed(1)} KB`);
    }
  }
  if (stale) process.exit(1);
  if (check) console.log('build.mjs --check: index.html and playground.js are what the build writes');
}
