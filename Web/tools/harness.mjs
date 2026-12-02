// The comparison harness's WebAssembly side (VX-1099). The Mac side is the test `webHarnessDump`
// (Tests/AmbientKitTests/WebHarnessTests.swift), which runs the SAME spec through the SAME glue natively.
//
//   node Web/tools/harness.mjs <spec.json> <out dir> [<Web/dist>]
//
// For each case of the spec (a scene, a seed, a size) it runs a show from a frozen clock that the harness
// moves itself (the spec's `unix` plus the steps taken), with the scripted pointer below, for
// `steps` steps of `dt`; it writes one line per step to <out>/<case>.hashes (the step and the frame's
// FNV-1a hash) and the raw RGBA frame at each checkpoint step to <out>/<case>-s<step>.rgba.
//
// The scripted pointer is integer arithmetic only, so both sides make exactly the same events: it sweeps
// the picture in a triangle wave, clicks every 36 steps, leaves for good at step 180 of every 240 and
// comes back at 240 (WebHarness.pointerEvents in Swift is the same function). A spec may add `runs`,
// clicks in one place on top of it (VX-1100: `runClicks`, WebHarness.runClicks in Swift).
//
// A case may carry `keepClear` (a box, scene pixels: the show is made with it) and `seek` ({ step, phase }:
// the year turned to `phase` at that step, after its pointer events and before its step) — VX-1100; the Mac
// side reads them the same way.
//
// A case's files are named by its scene, seed and size alone (`caseName`), so two cases that differ only in
// their box or their seek would write the same files, the second over the first. A spec with two such cases is
// refused before anything runs, naming both (VX-1100, ladder round 3, H3); the Mac side refuses it the same way.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [specPath, out, distArg] = process.argv.slice(2);
const dist = resolve(distArg ?? new URL('../dist', import.meta.url).pathname);
const spec = JSON.parse(readFileSync(specPath, 'utf8'));
const clashes = sameNamedCases(spec.cases);
if (clashes.length > 0) {
    console.error(`harness: ${specPath} refused — ${clashes.map(clashSentence).join('; ')}`);
    process.exit(2);
}
mkdirSync(out, { recursive: true });
const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
const bytes = readFileSync(join(dist, 'ambient.wasm'));
let engine = await loadAmbient(bytes);
engine.seekBudgetMs = 1e9;

export function pointerEvents(k, W, H) {
    const phase = k % 240;
    if (phase > 180) return [];
    if (phase === 180) return [['left']];
    const tri = (v, n) => { const a = v % (2 * n); return a < n ? a : 2 * n - 1 - a; };
    const x = tri(k * 7, W) + 0.5, y = tri(k * 5 + 3, H) + 0.5;
    return k % 36 === 0 ? [['clicked', x, y]] : [['moved', x, y]];
}

// A finger's wander round one spot, whole pixels.
const FINGER_X = [0, 2, -1, 1, -2, 0, 2, -1, 1, -2], FINGER_Y = [0, -1, 2, 1, -1, 2, 0, -2, -1, 1];

// A run is `count` clicks, `every` steps apart from `step`, round the point `x`, `y` thousandths of the
// way across and down the picture, each a finger's wander from it. Integer arithmetic only.
export function runClicks(k, W, H, runs) {
    const out = [];
    for (const r of runs) {
        if (k < r.step || (k - r.step) % r.every !== 0) continue;
        const i = Math.floor((k - r.step) / r.every);
        if (i >= r.count) continue;
        const x = Math.min(W - 1, Math.max(0, Math.floor((W * r.x) / 1000) + FINGER_X[i % 10]));
        const y = Math.min(H - 1, Math.max(0, Math.floor((H * r.y) / 1000) + FINGER_Y[i % 10]));
        out.push(['clicked', x + 0.5, y + 0.5]);
    }
    return out;
}

// A case's name, which names its files: its scene, seed and size (WebHarness.caseName in Swift, the same).
export function caseName(c) { return `${c.scene}-${c.seed}-${c.width}x${c.height}`; }

// The pairs of cases that would write the same files: [first, second, name], positions counted from 1, the first
// case of a name against each later one (WebHarness.sameNamedCases in Swift, the same).
export function sameNamedCases(cases) {
    const first = new Map(), clashes = [];
    cases.forEach((c, i) => {
        const name = caseName(c);
        if (first.has(name)) clashes.push([first.get(name) + 1, i + 1, name]);
        else first.set(name, i);
    });
    return clashes;
}

// The refusal's words for one pair.
export function clashSentence([a, b, name]) {
    return `cases ${a} and ${b} would both write ${name}.hashes (a case's files are named by its scene, seed and size; its keepClear and seek do not enter the name): give one of them another seed or size`;
}

export function fnv(frame) {
    const w = new Uint32Array(frame.buffer, frame.byteOffset, frame.length / 4);
    let h = 0x811c9dc5;
    for (let i = 0; i < w.length; i++) { h ^= w[i]; h = Math.imul(h, 0x01000193) >>> 0; }
    return h >>> 0;
}

const t0 = performance.now();
for (const c of spec.cases) {
    const name = caseName(c);
    engine.setClock(spec.unix, spec.utcOffset, { frozen: true, twelveHour: spec.twelveHour });
    const lines = [];
    const checkpoints = new Set(spec.checkpoints);
    let error = null, show = null;
    try {
        show = engine.createShow({ scene: c.scene, width: c.width, height: c.height, seed: BigInt(c.seed), keepClear: c.keepClear ?? null });
        for (let k = 1; k <= spec.steps; k++) {
            engine.setClock(spec.unix + (k - 1) * spec.dt, spec.utcOffset, { frozen: true });
            if (spec.pointer) {
                for (const [kind, x, y] of [...pointerEvents(k, c.width, c.height), ...runClicks(k, c.width, c.height, spec.runs ?? [])]) {
                    if (kind === 'moved') show.pointerMoved(x, y);
                    else if (kind === 'clicked') show.pointerClicked(x, y);
                    else show.pointerLeft();
                }
            }
            if (c.seek && c.seek.step === k) show.seekYear(c.seek.phase);
            show.step(spec.dt);
            const f = show.frame;
            lines.push(`${k} ${fnv(f).toString(16).padStart(8, '0')}`);
            if (checkpoints.has(k)) writeFileSync(join(out, `${name}-s${k}.rgba`), f);
        }
    } catch (e) {
        error = e;
        lines.push(`TRAP ${e.message}`);
    }
    writeFileSync(join(out, `${name}.hashes`), lines.join('\n') + '\n');
    if (error) {
        // A trap leaves the module's state unknown: the next case gets a fresh instance.
        engine = await loadAmbient(bytes);
        engine.seekBudgetMs = 1e9;
    } else {
        show.destroy();
    }
    console.log(`${name}: ${error ? 'TRAP at step ' + lines.length + ': ' + error.message : 'ok'}`);
}
console.log(`harness (wasm): ${spec.cases.length} cases in ${((performance.now() - t0) / 1000).toFixed(1)} s`);
