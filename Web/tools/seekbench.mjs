// How long seekYear takes in the module (VX-1099): for each seasonal scene, from a fixed seed, a seek to the
// middle of each season in turn — so three of the four are "back" a season or more, most of a year
// ahead — counting the steps until `seeking` is over, the wall time, the longest single step, and the
// seconds that is at 60 and at 12 steps a second.
//
//   node Web/tools/seekbench.mjs [--size 576x373] [--budget 8] [<Web/dist>]
import { readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const args = process.argv.slice(2);
const opt = (name, def) => { const i = args.indexOf(name); return i >= 0 ? args.splice(i, 2)[1] : def; };
const [w, h] = opt('--size', '576x373').split('x').map(Number);
const budget = Number(opt('--budget', '6'));
const dist = resolve(args[0] ?? new URL('../dist', import.meta.url).pathname);
const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
const engine = await loadAmbient(readFileSync(join(dist, 'ambient.wasm')));
engine.setClock(Date.UTC(2026, 10, 27, 20, 0, 0) / 1000, 0, { frozen: true });
engine.seekBudgetMs = budget;

const seasons = ['spring', 'summer', 'autumn', 'winter'];
console.log(`seekYear at ${w}x${h}, ${budget} ms a step: the unseen run, from the call until the turned year starts to dissolve in (the dissolve is ordinary steps)`);
console.log('| scene | from | to | unseen-run steps | wall ms (run) | longest step ms | run at 60 steps/s | run at 12 steps/s |');
console.log('|---|---|---|---|---|---|---|---|');
for (const s of engine.scenes.filter((s) => s.seasonal)) {
    const show = engine.createShow({ scene: s.name, width: w, height: h, seed: 1, dissolveSeconds: 0.5 });
    for (let i = 0; i < 12; i++) show.step(1 / 12);
    for (let q = 0; q < 4; q++) {
        const from = show.yearPhase();
        const target = (q + 0.5) / 4;
        let steps = 0, longest = 0, wall = 0;
        show.seekYear(target);
        // The unseen part: until the turned year starts dissolving in (the dissolve is ordinary steps).
        while (show.seeking && !show.dissolving && steps < 100000) {
            const a = performance.now();
            show.step(1 / 60);
            const t = performance.now() - a;
            wall += t;
            longest = Math.max(longest, t);
            steps++;
        }
        while (show.seeking) show.step(1 / 60);
        console.log(`| ${s.name} | ${from.toFixed(3)} | ${seasons[q]} (${target}) → ${show.yearPhase().toFixed(3)} | ${steps} | ${wall.toFixed(0)} | ${longest.toFixed(1)} | ${(steps / 60).toFixed(2)} s | ${(steps / 12).toFixed(2)} s |`);
    }
    show.destroy();
}
