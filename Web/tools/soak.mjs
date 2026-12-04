// The soak (VX-1099): every scene in the module for a long simulated time at speed, with a scripted
// pointer that moves, clicks (singly, in bursts of twenty scattered, and — VX-1100 — in bursts of twenty in
// one place) and leaves, turning the year of the seasonal ones now and then, to flush traps.
//
//   node Web/tools/soak.mjs [--minutes 30] [--speed 16] [--seeds 1,2,3] [--sizes 576x373,288x187,195x422]
//                           [--scenes a,b] [--seek-every 150] [--remake] [<Web/dist>]
//
// `--remake` (VX-1155) adds, for each scene with a year, each seed and each size: a show turned to each of its
// four seasons (where each reads as itself) and then remade at that size — so the scene is BUILT standing at
// that point of its year, its warm-up run there — and the remade show run for five seconds under the pointer.
//
// A trap (a WebAssembly "unreachable", Swift's precondition) is reported with the case, the step and the
// module's stack, and the run goes on with a fresh instance; the exit code is the number of traps.
import { readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const args = process.argv.slice(2);
const opt = (name, def) => { const i = args.indexOf(name); return i >= 0 ? args.splice(i, 2)[1] : def; };
const minutes = Number(opt('--minutes', '30'));
const speed = Number(opt('--speed', '16'));
const seeds = opt('--seeds', '1,2,3').split(',').map(Number);
const sizes = opt('--sizes', '576x373,288x187,195x422').split(',').map((s) => s.split('x').map(Number));
const only = opt('--scenes', null)?.split(',');
const seekEvery = Number(opt('--seek-every', '150'));
const remakes = args.includes('--remake') ? (args.splice(args.indexOf('--remake'), 1), true) : false;
const dist = resolve(args[0] ?? new URL('../dist', import.meta.url).pathname);
const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
const bytes = readFileSync(join(dist, 'ambient.wasm'));

const UNIX = Date.UTC(2026, 10, 27, 20, 0, 0) / 1000;
const dt = 1 / 12;
const steps = Math.ceil((minutes * 60) / (dt * speed));

let engine = await loadAmbient(bytes);
const names = [...engine.scenes.map((s) => s.name), 'koi'].filter((n) => !only || only.includes(n));
const seasonal = new Set(engine.scenes.filter((s) => s.seasonal).map((s) => s.name));

/** A deterministic little generator, so a trap can be replayed. */
function lcg(seed) { let s = seed >>> 0; return () => ((s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 2 ** 32); }

let traps = 0, remadeCases = 0;
const t0 = performance.now();
for (const name of names) {
    for (const seed of seeds) {
        for (const [w, h] of sizes) {
            engine.setClock(UNIX, 0, { frozen: true });
            const rand = lcg(seed * 7919 + w);
            let show = null, k = 0;
            const c0 = performance.now();
            try {
                show = engine.createShow({ scene: name, width: w, height: h, seed });
                show.speed = speed;
                let x = w / 2, y = h / 2, away = 0;
                for (k = 1; k <= steps; k++) {
                    engine.setClock(UNIX + k * dt, 0, { frozen: true });
                    if (away > 0) { away--; if (away === 0) { x = rand() * w; y = rand() * h; } }
                    else {
                        x = Math.min(w - 1, Math.max(0, x + (rand() - 0.5) * w * 0.2));
                        y = Math.min(h - 1, Math.max(0, y + (rand() - 0.5) * h * 0.2));
                        show.pointerMoved(x, y);
                        const r = rand();
                        if (r < 0.08) show.pointerClicked(x, y);
                        else if (r < 0.09) { show.pointerLeft(); away = 1 + Math.floor(rand() * 60); }
                        else if (r < 0.093) { // a burst of clicks, as a fast hand makes
                            for (let i = 0; i < 20; i++) show.pointerClicked(rand() * w, rand() * h);
                        }
                        else if (r < 0.096) { // a burst in one place, a finger's wander (VX-1100: planets' secret)
                            for (let i = 0; i < 20; i++) show.pointerClicked(x + (rand() - 0.5) * 6, y + (rand() - 0.5) * 6);
                        }
                    }
                    // The seasonal scenes: each seed starts the year in a different season, then turns it.
                    if (seasonal.has(name) && k === 1) show.seekYear((seed * 0.25 + 0.125) % 1);
                    else if (seasonal.has(name) && k % seekEvery === 0) show.seekYear(rand());
                    if (k % 400 === 0) show.restart();
                    show.step(dt);
                }
                const f = show.frame;
                if (f.length !== w * h * 4) throw new Error('frame size');
                show.destroy();
                console.log(`${name} seed ${seed} ${w}x${h}: ok (${minutes} min at ${speed}×, ${steps} steps, ${((performance.now() - c0) / 1000).toFixed(1)} s)`);
            } catch (e) {
                traps++;
                console.log(`${name} seed ${seed} ${w}x${h}: TRAP at step ${k}: ${e.message}\n${e.stack}`);
                engine = await loadAmbient(bytes);
            }
            if (remakes && seasonal.has(name)) await remakeEverySeason(name, seed, w, h);
        }
    }
}

/** --remake: the scene turned to each season, then remade at w × h (built standing there), and run on. */
async function remakeEverySeason(name, seed, w, h) {
    const { seasons } = engine.scenes.find((s) => s.name === name);
    for (const [q, phase] of seasons.entries()) {
        let source = null, made = null, k = 0, at = 'the turn';
        const rand = lcg(seed * 104729 + w * 31 + q);
        try {
            engine.setClock(UNIX, 0, { frozen: true });
            source = engine.createShow({ scene: name, width: 192, height: 124, seed: seed + 100 });
            source.step(dt);
            source.seekYear(phase);
            for (let n = 0; source.seeking && n < 20000; n++) source.step(dt);
            at = 'the remake';
            made = source.remake({ width: w, height: h, seed });
            at = 'the remade show';
            for (k = 1; k <= 60; k++) {
                engine.setClock(UNIX + k * dt, 0, { frozen: true });
                const x = rand() * w, y = rand() * h;
                made.pointerMoved(x, y);
                if (k % 6 === 0) made.pointerClicked(x, y);
                made.step(dt);
            }
            if (made.frame.length !== w * h * 4) throw new Error('frame size');
            remadeCases++;
        } catch (e) {
            traps++;
            console.log(`${name} seed ${seed} ${w}x${h}, remade in season ${q} (${phase}): TRAP in ${at}${at === 'the remade show' ? ` at step ${k}` : ''}: ${e.message}\n${e.stack}`);
            engine = await loadAmbient(bytes);
            continue;
        }
        made.destroy();
        source.destroy();
    }
}
console.log(`soak: ${names.length} scenes × ${seeds.length} seeds × ${sizes.length} sizes, ${minutes} simulated minutes each at ${speed}×: ${traps} traps, ${((performance.now() - t0) / 1000).toFixed(0)} s`
    + (remakes ? `; ${remadeCases} remakes, the year scenes built in each season at every size` : ''));
process.exit(traps);
