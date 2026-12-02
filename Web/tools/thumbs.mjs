// One still per web scene (VX-1099; `Web/build.sh --thumbs`), rendered through the module itself:
// Web/dist/thumbs/<name>.png at 288 × 187 scene pixels, seed 1. The clock is pinned to 4 PM UTC in June, so
// the scenes that follow the time of day are in late-afternoon light. The seasonal scenes are first turned
// to midsummer (seekYear lands them by day). Then the still is the brightest of the frames every five
// simulated seconds up to a minute in — from twenty seconds, or five after a seasonal scene's seek — so
// a scene with a short day of its own (the tea garden's, the valley's: ninety-odd seconds) is caught by
// day rather than in its night.
//   node Web/tools/thumbs.mjs <Web/dist>
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { encodePNG } from './png.mjs';

const dist = resolve(process.argv[2] ?? new URL('../dist', import.meta.url).pathname);
const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
const engine = await loadAmbient(readFileSync(join(dist, 'ambient.wasm')));
const W = 288, H = 187, DT = 1 / 12;
const AT = Date.UTC(2026, 5, 20, 16, 0, 0) / 1000; // 4 PM, a June afternoon
mkdirSync(join(dist, 'thumbs'), { recursive: true });
const luma = (f) => { let t = 0; for (let i = 0; i < f.length; i += 16) t += 0.2126 * f[i] + 0.7152 * f[i + 1] + 0.0722 * f[i + 2]; return t; };
for (const { name, seasonal } of engine.scenes) {
    let at = AT;
    engine.setClock(at, 0, { frozen: true, twelveHour: true });
    const show = engine.createShow({ scene: name, width: W, height: H, seed: 1, dissolveSeconds: 0.5 });
    const step = () => { at += DT; engine.setClock(at, 0, { frozen: true }); show.step(DT); };
    if (seasonal) {
        show.seekYear(0.375);
        while (show.seeking) step();
    }
    let best = null, bestLuma = -1;
    for (let k = 1; k <= Math.round(60 / DT); k++) {
        step();
        if (k * DT >= (seasonal ? 5 : 20) && k % Math.round(5 / DT) === 0) {
            const l = luma(show.frame);
            if (l > bestLuma) { bestLuma = l; best = Uint8ClampedArray.from(show.frame); }
        }
    }
    writeFileSync(join(dist, 'thumbs', `${name}.png`), encodePNG(best, W, H));
    show.destroy();
}
console.log(`thumbs: ${engine.scenes.length} stills at ${W}x${H} in ${join(dist, 'thumbs')}`);
