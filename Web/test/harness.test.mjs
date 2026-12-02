// The comparison harness's scripted pointer is the same function on both sides (VX-1099): the values the
// Swift side pins (WebHarnessTests.scriptedPointerIsPinned), pinned here too.
import { test } from 'node:test';
import assert from 'node:assert/strict';

// harness.mjs runs a spec when imported with arguments; import only its function by evaluating the source.
import { readFileSync, readdirSync, existsSync, mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
const src = readFileSync(new URL('../tools/harness.mjs', import.meta.url), 'utf8');
const body = src.slice(src.indexOf('export function pointerEvents'), src.indexOf('export function fnv'));
const [pointerEvents, runClicks, caseName, sameNamedCases] = new Function(
    `${body.replaceAll('export ', '')}; return [pointerEvents, runClicks, caseName, sameNamedCases];`)();
const WEB = fileURLToPath(new URL('..', import.meta.url));

test('the scripted pointer', () => {
    assert.deepEqual(pointerEvents(1, 576, 373), [['moved', 7.5, 8.5]]);
    assert.deepEqual(pointerEvents(36, 576, 373), [['clicked', 252.5, 183.5]]);
    assert.deepEqual(pointerEvents(100, 288, 187), [['moved', 124.5, 129.5]]);
    assert.deepEqual(pointerEvents(180, 288, 187), [['left']]);
    assert.deepEqual(pointerEvents(200, 288, 187), []);
});

test('the runs of clicks in one place (VX-1100)', () => {
    const runs = [{ step: 40, x: 180, y: 200, count: 5, every: 4 }];
    assert.deepEqual(runClicks(39, 576, 373, runs), []);
    assert.deepEqual(runClicks(40, 576, 373, runs), [['clicked', 103.5, 74.5]]);
    assert.deepEqual(runClicks(41, 576, 373, runs), []);
    assert.deepEqual(runClicks(48, 195, 422, runs), [['clicked', 34.5, 86.5]]);
    assert.deepEqual(runClicks(56, 576, 373, runs), [['clicked', 101.5, 73.5]]);
    assert.deepEqual(runClicks(60, 576, 373, runs), []);
    assert.deepEqual(runClicks(2, 64, 64, [{ step: 1, x: 1000, y: 0, count: 3, every: 1 }]), [['clicked', 63.5, 0.5]]);
});

// VX-1100, ladder round 3, H3: a case's files are named by its scene, seed and size alone, so two cases that differ
// only in their box (or their seek) wrote the same files, the second over the first, and the comparison counted one
// case where the spec had two. The harness refuses such a spec before it runs anything, naming both cases; the Mac
// side (WebHarnessTests) refuses it the same way.
const twoOfOneName = {
    unix: 1795825800, utcOffset: -28800, twelveHour: true, dt: 1 / 12, steps: 2, checkpoints: [2], pointer: false,
    cases: [
        { scene: 'city', seed: 1, width: 282, height: 130 },
        { scene: 'city', seed: 1, width: 282, height: 130, keepClear: { x: 47.9, y: 38.5, width: 185.6, height: 32.2 } },
    ],
};
test('a spec with two cases of one name (they differ only in keepClear) is refused, naming both, and writes nothing (H3)', () => {
    const dir = mkdtempSync(join(tmpdir(), 'harness-h3-'));
    try {
        const spec = join(dir, 'spec.json'), out = join(dir, 'out');
        writeFileSync(spec, JSON.stringify(twoOfOneName));
        let code = 0, stderr = '';
        try {
            // HARNESS= runs another copy (the red-on-old run: the harness before H3)
            execFileSync(process.execPath, [process.env.HARNESS ?? join(WEB, 'tools/harness.mjs'), spec, out, join(WEB, 'dist')], { stdio: 'pipe' });
        } catch (e) {
            code = e.status;
            stderr = String(e.stderr);
        }
        assert.notEqual(code, 0, 'refused');
        assert.match(stderr, /cases 1 and 2 would both write city-1-282x130\.hashes/, stderr);
        assert.equal(existsSync(out), false, 'nothing written');
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
    assert.deepEqual(sameNamedCases(twoOfOneName.cases), [[1, 2, 'city-1-282x130']]);
    assert.deepEqual(sameNamedCases([...twoOfOneName.cases, { ...twoOfOneName.cases[0], seek: { step: 1, phase: 0.6 } }]),
        [[1, 2, 'city-1-282x130'], [1, 3, 'city-1-282x130']], 'every later one against the first');
    assert.deepEqual(sameNamedCases([twoOfOneName.cases[0], { ...twoOfOneName.cases[0], seed: 2 }]), [], 'another seed: two names');
    assert.equal(caseName(twoOfOneName.cases[1]), 'city-1-282x130');
});

test('every spec in Web/harness passes the check: no two of its cases share a name (H3)', () => {
    const specs = readdirSync(join(WEB, 'harness')).filter((f) => /^spec-.*\.json$/.test(f)).sort();
    assert.deepEqual(specs, ['spec-city-keepclear.json', 'spec-drift.json', 'spec-full.json', 'spec-planets-secret.json',
        'spec-planets.json', 'spec-quick.json', 'spec-tall-frame.json']);
    for (const f of specs) {
        const spec = JSON.parse(readFileSync(join(WEB, 'harness', f), 'utf8'));
        assert.deepEqual(sameNamedCases(spec.cases), [], f);
    }
});
