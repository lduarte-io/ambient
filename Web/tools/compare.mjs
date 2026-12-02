// Sets the comparison harness's two sides beside each other (VX-1099).
//
//   node Web/tools/compare.mjs <mac dir> <wasm dir> [--diffs <dir>] [--json <file>]
//
// Per case: the first step whose frame hash differs (or "same" through every step), and at each
// checkpoint the fraction of pixels that differ. A module side that is missing (its run never wrote the
// case), shorter than the Mac's (a run that stopped part-way) or longer (more steps than the Mac's) is its
// own state — "missing", "short at step k", "long (n steps of m)" — and never counts as identical. With
// --diffs, a PNG per differing checkpoint: the Mac's frame, the module's, and the differing pixels in white.
import { readFileSync, readdirSync, existsSync, mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { encodePNG } from './png.mjs';

const args = process.argv.slice(2);
const [macDir, wasmDir] = args;
const diffsAt = args.indexOf('--diffs') >= 0 ? args[args.indexOf('--diffs') + 1] : null;
const jsonAt = args.indexOf('--json') >= 0 ? args[args.indexOf('--json') + 1] : null;
if (diffsAt) mkdirSync(diffsAt, { recursive: true });

const cases = readdirSync(macDir).filter((f) => f.endsWith('.hashes')).map((f) => f.slice(0, -7)).sort();
const rows = [];
for (const name of cases) {
    const mac = readFileSync(join(macDir, name + '.hashes'), 'utf8').trim().split('\n');
    const wasmFile = join(wasmDir, name + '.hashes');
    const missing = !existsSync(wasmFile);
    const wasm = missing ? [] : readFileSync(wasmFile, 'utf8').trim().split('\n').filter((l) => l !== '');
    let firstDiff = null, trap = null, state = missing ? 'missing' : null;
    const n = wasm.some((l) => l.startsWith('TRAP')) ? mac.length : Math.min(mac.length, wasm.length);
    for (let i = 0; i < n; i++) {
        if (wasm[i]?.startsWith('TRAP')) { trap = `${wasm[i]} (step ${i + 1})`; firstDiff = i + 1; break; }
        if (mac[i] !== wasm[i]) { firstDiff = i + 1; break; }
    }
    // Agreeing as far as both go is not agreeing: a side that stops early is short, one that runs on is long.
    if (!missing && firstDiff === null && wasm.length !== mac.length) {
        state = wasm.length < mac.length ? `short at step ${n + 1}` : `long (${wasm.length} steps of ${mac.length})`;
    }
    const [, w, h] = name.match(/-(\d+)x(\d+)$/).map(Number);
    const checkpoints = readdirSync(macDir).filter((f) => f.startsWith(name + '-s') && f.endsWith('.rgba') && existsSync(join(wasmDir, f)))
        .map((f) => Number(f.slice(name.length + 2, -5))).sort((a, b) => a - b);
    const fractions = {};
    for (const s of checkpoints) {
        const mf = join(macDir, `${name}-s${s}.rgba`), wf = join(wasmDir, `${name}-s${s}.rgba`);
        if (!existsSync(wf)) { fractions[s] = null; continue; }
        const a = readFileSync(mf), b = readFileSync(wf);
        let diff = 0;
        const mask = Buffer.alloc(a.length);
        for (let i = 0; i < a.length; i += 4) {
            const d = a[i] !== b[i] || a[i + 1] !== b[i + 1] || a[i + 2] !== b[i + 2];
            if (d) diff++;
            mask[i] = mask[i + 1] = mask[i + 2] = d ? 255 : 0;
            mask[i + 3] = 255;
        }
        fractions[s] = diff / (a.length / 4);
        if (diff && diffsAt) {
            const strip = Buffer.alloc(a.length * 3);
            for (let y = 0; y < h; y++) {
                a.copy(strip, (y * 3 * w) * 4, y * w * 4, (y + 1) * w * 4);
                b.copy(strip, (y * 3 * w + w) * 4, y * w * 4, (y + 1) * w * 4);
                mask.copy(strip, (y * 3 * w + 2 * w) * 4, y * w * 4, (y + 1) * w * 4);
            }
            writeFileSync(join(diffsAt, `${name}-s${s}.png`), encodePNG(strip, w * 3, h, 1));
        }
    }
    rows.push({ name, steps: n, firstDiff, trap, state, fractions });
}

const fmt = (f) => (f === null || f === undefined ? 'missing' : f === 0 ? '0' : f < 0.0001 ? f.toExponential(1) : (f * 100).toFixed(2) + '%');
const cps = [...new Set(rows.flatMap((r) => Object.keys(r.fractions).map(Number)))].sort((a, b) => a - b);
console.log(`| case | first differing step | ${cps.map((s) => `differing pixels at step ${s}`).join(' | ')} |`);
console.log(`|---|---|${cps.map(() => '---').join('|')}|`);
for (const r of rows) {
    console.log(`| ${r.name} | ${r.trap ?? r.state ?? (r.firstDiff ?? `same (all ${r.steps})`)} | ${cps.map((s) => fmt(r.fractions[s])).join(' | ')} |`);
}
const exact = rows.filter((r) => r.firstDiff === null && r.state === null).length;
console.log(`\n${exact} of ${rows.length} cases identical at every step.`);
if (jsonAt) writeFileSync(jsonAt, JSON.stringify(rows, null, 2));
