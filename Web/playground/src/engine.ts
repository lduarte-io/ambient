// Getting the engine: once per page, lazily, shared by every show on it.
//
// The real engine is Ambient's scene code compiled to WebAssembly: Web/dist, this
// repo's one copy (./files.ts). Its loader, ambient-engine.js, is imported at run
// time from there and never bundled into the page's script, and the module,
// ambient.wasm, is fetched from there by URL; a server sending the module with the
// wrong Content-Type still works (the loader falls back to the bytes). Served
// without Web/dist beside the page, loading fails and every still simply stays.
//
// Nothing here runs at page load. The first loadEngine() call fetches the loader
// and the module, once; later calls share the one engine.
//
// (On the site this page came from, the loader and the module were copied into the
// site by a script and found with Vite's import.meta.glob, and the stand-in engine,
// ./standin.ts, answered instead on its dev server when the address carried
// ?standin. Here the engine is always beside the page, and the stand-in serves the
// tests alone: the page's script never imports it.)

import { syncClock } from './clock.ts';
import type { AmbientEngine, LoadAmbient } from './engine-types.ts';
import { ENGINE } from './files.ts';

let pending: Promise<AmbientEngine> | null = null;
let ready: AmbientEngine | null = null;

/** A file of the engine's, as a URL against the page. */
const engineFile = (name: string) => new URL(`${ENGINE}${name}`, document.baseURI).href;

/** The engine if it has already loaded, else null (no fetch). */
export const loadedEngine = () => ready;

/** Whether this page carries an engine at all: here always (Web/dist is in the repo); a load that
 *  fails all the same (the folder not served, offline) keeps the stills. */
export function engineInstalled(): boolean {
  return true;
}

export function loadEngine(): Promise<AmbientEngine> {
  if (pending) return pending;
  pending = (async () => {
    // a URL, not a name the bundler could resolve: the loader stays Web/dist's own file
    const { loadAmbient } = (await import(engineFile('ambient-engine.js'))) as { loadAmbient: LoadAmbient };
    const engine = await loadAmbient(fetch(engineFile('ambient.wasm')));
    syncClock(engine);
    ready = engine;
    return engine;
  })();
  // a failed load (offline, blocked) may be tried again by a later gesture
  pending.catch(() => {
    pending = null;
  });
  return pending;
}
