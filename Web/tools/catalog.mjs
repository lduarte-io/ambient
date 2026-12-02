// Prints the catalog the page reads (scenes.json), read back from the module through the real loader
// (VX-1099; Web/build.sh calls it).   node Web/tools/catalog.mjs <Web/dist>
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const dist = process.argv[2];
const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
const engine = await loadAmbient(readFileSync(join(dist, 'ambient.wasm')));
process.stdout.write(JSON.stringify(engine.scenes, null, 2) + '\n');
