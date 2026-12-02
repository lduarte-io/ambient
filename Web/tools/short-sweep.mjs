// The short-heights sweep (VX-1100 U4): a scene at the smallest heights a page can give it, alone through
// its four seasons, and entered by `go` from every other scene mid-run, in ONE module per run of cases (as a
// page keeps one module for every show it makes), so memory a fault leaves wrong shows up later. It reports
// traps and HANGS: the cases run in a worker, and one that has not finished in --hang-seconds is a hang (the
// worker is stopped, and the run goes on with a fresh one from the next case).
//
//   node Web/tools/short-sweep.mjs [--scene city] [--heights 64-80] [--widths 64,96,240,432,864]
//                                  [--seeds 1-8] [--hours 13,21] [--hang-seconds 20] [<Web/dist>]
//
// The exit code is the number of traps and hangs.
import { readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';

const range = (s) => s.split(',').flatMap((p) => {
    const [a, b] = p.split('-').map(Number);
    return b === undefined ? [a] : Array.from({ length: b - a + 1 }, (_, i) => a + i);
});

if (isMainThread) {
    const args = process.argv.slice(2);
    const opt = (name, def) => { const i = args.indexOf(name); return i >= 0 ? args.splice(i, 2)[1] : def; };
    const scene = opt('--scene', 'city');
    const heights = range(opt('--heights', '64-80'));
    const widths = range(opt('--widths', '64,96,240,432,864'));
    const seeds = range(opt('--seeds', '1-8'));
    const hours = range(opt('--hours', '13,21'));
    const hangMs = Number(opt('--hang-seconds', '20')) * 1000;
    const dist = resolve(args[0] ?? fileURLToPath(new URL('../dist', import.meta.url)));
    const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
    const engine = await loadAmbient(readFileSync(join(dist, 'ambient.wasm')));
    const others = [...engine.scenes.map((s) => s.name), 'koi'].filter((n) => n !== scene);
    const cases = [];
    for (const h of heights) for (const w of widths) for (const seed of seeds) {
        for (const hour of hours) cases.push({ kind: 'alone', first: scene, w, h, seed, hour });
        for (const first of others) cases.push({ kind: 'into', first, to: scene, w, h, seed, hour: hours[0] });
    }
    const t0 = performance.now();
    const failures = [];
    let next = 0, ran = 0;
    while (next < cases.length) {
        await new Promise((done) => {
            const worker = new Worker(fileURLToPath(import.meta.url), { workerData: { dist, scene, cases, from: next } });
            let current = next, timer = null;
            const arm = () => { clearTimeout(timer); timer = setTimeout(() => {
                failures.push(`HANG ${label(cases[current])}`);
                console.log(`HANG ${label(cases[current])}`);
                next = current + 1;
                worker.terminate().then(done);
            }, hangMs); };
            arm();
            worker.on('message', (m) => {
                if (m.start !== undefined) { current = m.start; arm(); }
                if (m.trap) { failures.push(`TRAP ${label(cases[m.i])}: ${m.trap}`); console.log(`TRAP ${label(cases[m.i])}: ${m.trap}`); }
                if (m.done !== undefined) { ran++; next = m.done + 1; }
            });
            worker.on('exit', () => { clearTimeout(timer); done(); });
            worker.on('error', (e) => { clearTimeout(timer); console.log(`worker error: ${e.message}`); next = current + 1; done(); });
        });
    }
    const s = ((performance.now() - t0) / 1000).toFixed(0);
    console.log(`short-sweep (${scene}): ${cases.length} cases (${cases.filter((c) => c.kind === 'alone').length} alone, ` +
        `${cases.filter((c) => c.kind === 'into').length} into it from another scene), ${ran} ran to the end, ` +
        `${failures.filter((f) => f.startsWith('TRAP')).length} traps, ${failures.filter((f) => f.startsWith('HANG')).length} hangs, ${s} s`);
    process.exit(failures.length);
} else {
    const { dist, scene, cases, from } = workerData;
    const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
    const module = new WebAssembly.Module(readFileSync(join(dist, 'ambient.wasm')));
    let engine = await loadAmbient(module);
    const points = engine.scenes.find((s) => s.name === scene)?.seasons ?? null;
    const dt = 1 / 12;
    for (let i = from; i < cases.length; i++) {
        parentPort.postMessage({ start: i });
        const c = cases[i];
        let t = Date.UTC(2026, 10, 28, c.hour + 7, 0, 0) / 1000; // c.hour in UTC−7
        const tick = (s, n) => { for (let k = 0; k < n; k++) { t += dt; engine.setClock(t, -7 * 3600, { frozen: true }); s.step(dt); } };
        const settle = (s, cap) => { let k = 0; while ((s.seeking || s.dissolving) && k < cap) { tick(s, 1); k++; } };
        try {
            engine.setClock(t, -7 * 3600, { frozen: true });
            const s = engine.createShow({ scene: c.first, width: c.w, height: c.h, seed: c.seed, fps: 12 });
            tick(s, 12);
            if (c.kind === 'alone') {
                for (const p of points ?? []) { s.seekYear(p); settle(s, 400); tick(s, 12); }
            } else {
                s.pointerMoved(c.w / 2, c.h / 2);
                s.go(scene);
                tick(s, 18); // mid-dissolve
                s.pointerClicked(c.w / 3, c.h / 2);
                settle(s, 200);
                if (points) { s.seekYear(0.38); settle(s, 400); } // high summer: the shimmer's season
                tick(s, 24);
            }
            s.destroy();
        } catch (err) {
            parentPort.postMessage({ i, trap: err.message });
            engine = await loadAmbient(module);
        }
        parentPort.postMessage({ done: i });
    }
}

function label(c) { return `${c.kind === 'alone' ? c.first + ' alone' : c.first + ' → ' + c.to} ${c.w}×${c.h} seed ${c.seed} at ${c.hour}:00`; }
