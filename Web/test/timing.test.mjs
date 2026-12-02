// The step-time budget (VX-1099): the median and 95th-percentile ms per step of every scene at 576 × 373
// under Node, against Web/dist/ through the real loader. Over 4 ms median is flagged (printed); the test
// fails only past a frame at 60 Hz (16 ms), which no scene comes near.   node --test Web/test/
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { join } from 'node:path';

const dist = fileURLToPath(new URL('../dist/', import.meta.url));
const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
const engine = await loadAmbient(readFileSync(join(dist, 'ambient.wasm')));
engine.setClock(Date.UTC(2026, 10, 28, 0, 0, 0) / 1000, -8 * 3600, { frozen: true });

test('step time per scene at 576x373 (12 steps a second, a moving pointer)', () => {
    const rows = [];
    for (const { name } of engine.scenes) {
        const show = engine.createShow({ scene: name, width: 576, height: 373, seed: 1 });
        for (let i = 0; i < 24; i++) show.step(1 / 12); // warm up
        const times = [];
        for (let i = 0; i < 240; i++) {
            show.pointerMoved(100 + (i * 3) % 376, 80 + (i * 2) % 213);
            const t = performance.now();
            show.step(1 / 12);
            times.push(performance.now() - t);
        }
        show.destroy();
        times.sort((a, b) => a - b);
        const median = times[times.length >> 1], p95 = times[Math.floor(times.length * 0.95)];
        rows.push({ name, median, p95 });
    }
    console.log('| scene | median ms | p95 ms |\n|---|---|---|');
    for (const r of rows) {
        console.log(`| ${r.name} | ${r.median.toFixed(2)} | ${r.p95.toFixed(2)} |${r.median > 4 ? ' FLAG: over 4 ms median' : ''}`);
    }
    for (const r of rows) assert.ok(r.median < 16, `${r.name}: ${r.median.toFixed(2)} ms median`);
});
