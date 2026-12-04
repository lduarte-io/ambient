// The engine's own tests (VX-1099), against Web/dist/ through the real loader:  node --test Web/test/
// (Build first: Web/build.sh.)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { join } from 'node:path';

const dist = fileURLToPath(new URL('../dist/', import.meta.url));
const { loadAmbient } = await import(pathToFileURL(join(dist, 'ambient-engine.js')).href);
const bytes = readFileSync(join(dist, 'ambient.wasm'));
const engine = await loadAmbient(bytes);

/** 4 PM in Los Angeles on 2026-11-27, frozen: every test reads the same hour. */
const UNIX = Date.UTC(2026, 10, 28, 0, 0, 0) / 1000;
const OFFSET = -8 * 3600;
engine.setClock(UNIX, OFFSET, { frozen: true, twelveHour: true });

const SMALL = { width: 96, height: 64 };

function hash(frame) {
    const w = new Uint32Array(frame.buffer, frame.byteOffset, frame.length / 4);
    let h = 0x811c9dc5;
    for (let i = 0; i < w.length; i++) { h ^= w[i]; h = Math.imul(h, 0x01000193) >>> 0; }
    return h >>> 0;
}

function differing(a, b) {
    let n = 0;
    for (let i = 0; i < a.length; i += 4) if (a[i] !== b[i] || a[i + 1] !== b[i + 1] || a[i + 2] !== b[i + 2]) n++;
    return n / (a.length / 4);
}

function run(show, steps, dt = 1 / 12) { for (let i = 0; i < steps; i++) show.step(dt); }

test('the catalog is the web play order, with the contract fields', () => {
    const names = engine.scenes.map((s) => s.name);
    const order = ['koi-color', 'planets', 'koi-ripple', 'jellyfish', 'reef', 'tea-garden', 'bonsai', 'valley', 'high-country',
        'city', 'starlings', 'fireflies', 'night-sky', 'rain', 'sand-garden'].filter((n) => n !== 'planets' || names.includes('planets'));
    assert.deepEqual(names, order);
    for (const s of engine.scenes) {
        assert.equal(typeof s.title, 'string');
        assert.ok(['seasons', 'water', 'places', 'blackAndWhite'].includes(s.group), s.group);
        assert.equal(typeof s.color, 'boolean');
        assert.equal(typeof s.drawsPointer, 'boolean');
        assert.equal(s.seasonal, ['tea-garden', 'valley', 'city', 'high-country', 'bonsai'].includes(s.name), s.name);
    }
    const json = JSON.parse(readFileSync(join(dist, 'scenes.json'), 'utf8'));
    assert.deepEqual(json, engine.scenes.map((s) => ({ ...s })));
});

test('every scene makes a non-blank frame that changes over time', () => {
    for (const { name } of engine.scenes) {
        const show = engine.createShow({ scene: name, width: 192, height: 124, seed: 1 });
        run(show, 2);
        const first = Uint8ClampedArray.from(show.frame);
        assert.equal(first.length, 192 * 124 * 4);
        let lit = 0, opaque = true;
        for (let i = 0; i < first.length; i += 4) {
            if (first[i] | first[i + 1] | first[i + 2]) lit++;
            if (first[i + 3] !== 255) opaque = false;
        }
        assert.ok(opaque, `${name}: alpha is 255 everywhere`);
        assert.ok(lit > 0.01 * 192 * 124, `${name}: a frame with something in it (${lit} lit pixels)`);
        run(show, 60);
        assert.notEqual(hash(show.frame), hash(first), `${name}: the picture moves in five seconds`);
        show.destroy();
    }
});

test('a fixed seed is deterministic across two shows', () => {
    for (const { name } of engine.scenes) {
        const a = engine.createShow({ scene: name, ...SMALL, seed: 42n });
        const b = engine.createShow({ scene: name, ...SMALL, seed: 42 });
        for (let i = 0; i < 30; i++) {
            a.step(1 / 12);
            b.step(1 / 12);
            assert.equal(hash(a.frame), hash(b.frame), `${name}, step ${i + 1}`);
        }
        a.destroy();
        b.destroy();
    }
});

test('a click on koi-ripple changes the picture compared with no click', () => {
    const quiet = engine.createShow({ scene: 'koi-ripple', width: 288, height: 187, seed: 5 });
    const clicked = engine.createShow({ scene: 'koi-ripple', width: 288, height: 187, seed: 5 });
    run(quiet, 12);
    run(clicked, 12);
    assert.equal(hash(quiet.frame), hash(clicked.frame));
    clicked.pointerClicked(144, 93);
    quiet.pointerMoved(144, 93);
    run(quiet, 6);
    run(clicked, 6);
    assert.ok(differing(quiet.frame, clicked.frame) > 0.001, 'the ripple shows');
    quiet.destroy();
    clicked.destroy();
});

test('two shows alive at once do not disturb each other', () => {
    // A show stepped alone, against the same show stepped while another runs beside it at 16×.
    const alone = engine.createShow({ scene: 'koi-color', ...SMALL, seed: 9 });
    const hashes = [];
    for (let i = 0; i < 40; i++) { alone.step(1 / 12); hashes.push(hash(alone.frame)); }
    alone.destroy();
    const watched = engine.createShow({ scene: 'koi-color', ...SMALL, seed: 9 });
    const other = engine.createShow({ scene: 'city', width: 192, height: 124, seed: 3 });
    other.speed = 16;
    for (let i = 0; i < 40; i++) {
        other.pointerMoved(i, i);
        other.step(1 / 12);
        watched.step(1 / 12);
        if (i === 20) other.go('valley');
        assert.equal(hash(watched.frame), hashes[i], `step ${i + 1}`);
    }
    assert.equal(watched.speed, 1);
    watched.destroy();
    other.destroy();
});

test('destroy frees: 200 shows made and destroyed leave the memory bounded', () => {
    assert.equal(engine.liveShows, 0);
    const start = engine.memoryBytes;
    let afterFirstRound = null;
    for (let i = 0; i < 200; i++) {
        const s = engine.createShow({ scene: engine.scenes[i % engine.scenes.length].name, width: 160, height: 104, seed: i });
        s.step(1 / 12);
        s.destroy();
        assert.equal(s.destroyed, true);
        if (i === 2 * engine.scenes.length - 1) afterFirstRound = engine.memoryBytes;
    }
    assert.equal(engine.liveShows, 0);
    const end = engine.memoryBytes;
    // The module's memory never shrinks, but once every scene has been made (twice) it stops growing.
    assert.ok(end - afterFirstRound <= 4 * 1048576, `grew ${(end - afterFirstRound) / 1048576} MB after the first rounds`);
    assert.ok(end - start <= 64 * 1048576, `grew ${(end - start) / 1048576} MB in all`);
});

test('a destroyed show does nothing and says so', () => {
    const s = engine.createShow({ scene: 'rain', ...SMALL, seed: 1 });
    s.destroy();
    s.step(1);
    s.pointerMoved(1, 1);
    s.go('koi-color');
    assert.equal(s.frame.length, 0);
    assert.equal(s.scene, null);
    assert.equal(s.destroyed, true);
});

test('the frame view survives the memory growing', () => {
    const s = engine.createShow({ scene: 'koi-color', ...SMALL, seed: 2 });
    s.step(1 / 12);
    const before = hash(s.frame);
    // Make the module grow: a large show, then gone.
    const big = engine.createShow({ scene: 'koi-color', width: 1600, height: 1000, seed: 2 });
    big.step(1 / 12);
    big.destroy();
    assert.equal(hash(s.frame), before);
    s.destroy();
});

test('go, restart, speed and the names', () => {
    const s = engine.createShow({ scene: 'koi-color', ...SMALL, seed: 3 });
    s.step(1 / 12);
    assert.equal(s.scene, 'koi-color');
    s.go('jellyfish');
    assert.equal(s.scene, 'jellyfish');
    assert.equal(s.dissolving, true);
    run(s, 40); // the default dissolve is 3 s
    assert.equal(s.dissolving, false);
    assert.equal(s.scene, 'jellyfish');
    s.restart();
    assert.equal(s.dissolving, true);
    assert.equal(s.scene, 'jellyfish');
    s.speed = 8;
    assert.equal(s.speed, 8);
    s.speed = 1000;
    assert.equal(s.speed, 32);
    assert.throws(() => s.go('no-such-scene'));
    assert.throws(() => engine.createShow({ scene: 'no-such-scene', ...SMALL }));
    assert.equal(engine.minSide, 64);
    assert.throws(() => engine.createShow({ scene: 'city', width: 63, height: 200 }), RangeError);
    assert.throws(() => engine.createShow({ scene: 'city', width: 200, height: 40 }), RangeError);
    engine.createShow({ scene: 'city', width: 64, height: 64, seed: 1 }).destroy();
    s.destroy();
    const koi = engine.createShow({ scene: 'koi', ...SMALL, seed: 1 });
    koi.step(1 / 12);
    assert.equal(koi.scene, 'koi');
    koi.destroy();
});

test('yearPhase is null without a year and in 0..1 with one; seekYear turns the year', () => {
    engine.seekBudgetMs = 8;
    for (const { name, seasonal } of engine.scenes) {
        const s = engine.createShow({ scene: name, width: 160, height: 104, seed: 4, dissolveSeconds: 0.5 });
        s.step(1 / 12);
        const p = s.yearPhase();
        if (!seasonal) {
            assert.equal(p, null, name);
            s.seekYear(0.5);
            assert.equal(s.seeking, false, name);
            s.destroy();
            continue;
        }
        assert.ok(p >= 0 && p < 1, `${name}: ${p}`);
        // Mid-way through the season after the present one.
        const target = (Math.floor(p * 4) + 1.5) / 4 % 1;
        s.seekYear(target);
        assert.equal(s.seeking, true, name);
        assert.equal(s.yearPhase(), target, `${name}: while seeking, the phase it turns to`);
        let steps = 0;
        while (s.seeking && steps < 5000) { s.step(1 / 12); steps++; }
        assert.equal(s.seeking, false, `${name}: the seek ends (${steps} steps)`);
        const q = s.yearPhase();
        assert.equal(Math.floor(q * 4), Math.floor(target * 4), `${name}: lands in the season asked for (${target} → ${q})`);
        s.destroy();
    }
});

// VX-1100: each scene with a year names where its seasons read as themselves (a season glyph turns the
// year there). The measure for "not winter": the share of the ground (the lower 45%) that is pale and
// colourless — snow, in sun or under a snowfall's overcast (WebGlueTests.paleGround, the same rule).
function paleGround(f, w, h) {
    let n = 0, t = 0;
    for (let y = Math.floor(h * 0.55); y < h; y++) for (let x = 0; x < w; x++) {
        const o = (y * w + x) * 4, r = f[o], g = f[o + 1], b = f[o + 2];
        t++;
        if (Math.min(r, g, b) > 110 && Math.max(r, g, b) - Math.min(r, g, b) < 50 && b >= r - 10) n++;
    }
    return n / t;
}

test('each scene with a year names where its seasons read as themselves, in the catalog', () => {
    for (const s of engine.scenes) {
        if (!s.seasonal) { assert.equal(s.seasons, undefined, s.name); continue; }
        assert.equal(s.seasons.length, 4, s.name);
        s.seasons.forEach((p, q) => assert.ok(p >= 0 && p < 1 && Math.floor(p * 4) === q, `${s.name}: ${p} in quarter ${q}`));
        assert.ok(Object.isFrozen(s.seasons), `${s.name}: read-only`);
    }
    assert.deepEqual([...engine.scenes.find((s) => s.name === 'valley').seasons], [0.12, 0.3, 0.6, 0.8]);
});

test('the spring point, from winter, lands out of the snow (the old 0.06 did not, in the valley and the high country)', () => {
    engine.seekBudgetMs = 1e9;
    const W = 160, H = 104;
    for (const name of ['valley', 'high-country']) {
        const { seasons } = engine.scenes.find((s) => s.name === name);
        for (const seed of [1, 2, 3]) {
            const landed = {};
            for (const [label, target] of [['spring', seasons[0]], ['old', 0.06]]) {
                const s = engine.createShow({ scene: name, width: W, height: H, seed, fps: 12, dissolveSeconds: 0.5 });
                s.step(1 / 12);
                s.seekYear(seasons[3]);
                while (s.seeking) s.step(1 / 12);
                s.seekYear(target);
                while (s.seeking) s.step(1 / 12);
                landed[label] = paleGround(s.frame, W, H);
                s.destroy();
            }
            assert.ok(landed.spring < 0.25, `${name} seed ${seed}: spring is ${(landed.spring * 100).toFixed(0)}% pale ground`);
            assert.ok(landed.old > 0.35, `${name} seed ${seed}: the old target was ${(landed.old * 100).toFixed(0)}% (the measure bites)`);
        }
    }
    engine.seekBudgetMs = 6;
});

test('the loader takes a path, a file URL, bytes, a compiled module and a Response', async () => {
    const url = new URL('../dist/ambient.wasm', import.meta.url);
    const fromPath = await loadAmbient(fileURLToPath(url));
    const fromUrl = await loadAmbient(url);
    const fromModule = await loadAmbient(new WebAssembly.Module(bytes));
    const fromResponse = await loadAmbient(new Response(bytes, { headers: { 'Content-Type': 'application/wasm' } }));
    const wrongType = await loadAmbient(Promise.resolve(new Response(bytes, { headers: { 'Content-Type': 'text/plain' } })));
    for (const e of [fromPath, fromUrl, fromModule, fromResponse, wrongType]) {
        assert.deepEqual(e.scenes.map((s) => s.name), engine.scenes.map((s) => s.name));
        e.setClock(UNIX, OFFSET, { frozen: true, twelveHour: true });
        const s = e.createShow({ scene: 'koi-color', ...SMALL, seed: 1 });
        s.step(1 / 12);
        assert.equal(s.frame.length, SMALL.width * SMALL.height * 4);
        s.destroy();
    }
});

// VX-1100 (found by U3's search for note 5; traced and fixed by U4): the city at its shortest heights. Two
// faults, both in its layout on a picture shorter than its street (a page reaches 64 rows with a short,
// wide window: 720 × 192 at 1× fits to 240 × 64):
// - summer's shimmer shifts the rows just above the road through a raw pointer, and at 64 … 67 rows its
//   band ran a row or two past the canvas: it overwrote the next block's header in the module's memory, so
//   the show trapped when it was freed (memory access out of bounds), or a later show hung or read an array
//   out of range. In a hot, clear summer midday only (CityScene.drawShimmer);
// - the billboard's neighbour, kept 14 rows under the billboard's building, was a building of negative
//   height at a ground under 42 rows (69 rows and less): its wall's rows turned inside out and trapped
//   (unreachable). Depends on the seed only (CityLayout.buildRow).
// Each case runs in a module of its own, so one case's trap cannot hide or cause another's. Red on the
// module before the fix: every one of these trapped.
test('the city at its shortest heights runs without trapping (it trapped at 64 … 69 rows)', async () => {
    const module = new WebAssembly.Module(bytes);
    const traps = [];
    const heat = (p) => { const s = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); }; return s(0.27, 0.34, p) * (1 - s(0.44, 0.5, p)); };
    let summers = 0;
    // the shimmer: summer's seeds at 1 PM in UTC−7, 64 … 67 rows
    const alone = [[240, 64, 4], [320, 64, 3], [400, 64, 1], [640, 64, 7], [240, 65, 4], [240, 66, 4], [240, 67, 7], [320, 67, 2]];
    // the billboard's neighbour: into the city by `go` from another scene (the Director's seed for it)
    const into = [['night-sky', 280, 64, 4], ['night-sky', 320, 64, 4], ['rain', 280, 64, 4], ['sand-garden', 320, 64, 4]];
    for (const [first, w, h, seed] of [...alone.map((c) => ['city', ...c]), ...into]) {
        let t = Date.UTC(2026, 10, 28, 20, 0, 0) / 1000;
        try {
            const e = await loadAmbient(module);
            e.setClock(t, -7 * 3600, { frozen: true });
            const s = e.createShow({ scene: first, width: w, height: h, seed, fps: 30 });
            if (first !== 'city') { s.step(1 / 30); s.go('city'); }
            else if (heat(s.yearPhase()) > 0.5) summers++;
            for (let i = 0; i < 60; i++) { t += 1 / 30; e.setClock(t, -7 * 3600, { frozen: true }); s.step(1 / 30); }
            s.destroy();
        } catch (err) { traps.push(`${first} ${w} × ${h} seed ${seed}: ${err.message}`); }
    }
    assert.ok(summers >= 6, `the shimmer's cases are summer's (${summers}), so the test bites`);
    assert.deepEqual(traps, []);
});

// VX-1100 (note 6): a box to keep clear, through the loader. The city builds its billboard clear of it; it
// is read as a scene is built, so setting it on a live show moves nothing on screen.
test('keepClear: made with it, read back, nonsense read as none; the city builds round it; setting it moves nothing on screen', () => {
    const size = { width: 576, height: 373 };
    const box = { x: 130, y: 117, width: 316, height: 84 }; // a laptop's title over this show
    const boxed = engine.createShow({ scene: 'city', ...size, seed: 1, keepClear: box });
    assert.deepEqual(boxed.keepClear, box);
    assert.ok(Object.isFrozen(boxed.keepClear));
    const plain = engine.createShow({ scene: 'city', ...size, seed: 1 });
    assert.equal(plain.keepClear, null);
    run(boxed, 2);
    run(plain, 2);
    assert.ok(differing(boxed.frame, plain.frame) > 0.01, 'the city with the box is laid out round it');
    // setting it on a live show changes nothing on screen: a show set to the box mid-run keeps stepping
    // exactly as its twin left alone
    const twin = engine.createShow({ scene: 'city', ...size, seed: 1 });
    run(twin, 2);
    plain.keepClear = box;
    for (let i = 0; i < 24; i++) { plain.step(1 / 12); twin.step(1 / 12); assert.equal(hash(plain.frame), hash(twin.frame), `step ${i}`); }
    for (const nonsense of [{ x: 0, y: 0, width: 0, height: 5 }, { x: NaN, y: 0, width: 5, height: 5 }, 'box', 7, undefined]) {
        plain.keepClear = nonsense;
        assert.equal(plain.keepClear, null, String(nonsense));
    }
    for (const s of [boxed, plain, twin]) s.destroy();
});

// VX-1155. Her words (2026-12-02): "whenever I resize the screen, it changes what season i was on." A page rebuilding
// its picture at a new size asks the live show to `remake` itself (the contract, ambient-engine.d.ts), and the engine
// decides what carries — Ambient's own rebuild (notes/vx-1152-plan.md, R-A2). The new show first appears where the
// old one stood: built there, never turned there after (rule 2). A module from before `remake` is asked the only way a
// page could ask it then — a new show of the same scene at the new size — so on it these fail for the bug's own reason,
// at their "stood at …" lines. The tolerance: a remade show is built standing at the carried point and is read before
// any step; a year from a fresh seed is anywhere in it.
const apart = (a, b) => { const d = Math.abs(a - b) % 1; return Math.min(d, 1 - d); };
const remakeOf = (show, o) => (typeof show.remake === 'function' ? show.remake(o) : engine.createShow({ scene: show.scene, ...o }));
const YEAR_SCENES = ['tea-garden', 'bonsai', 'valley', 'high-country', 'city'];

test('a show remade at another size stands where the old one stood in its year, in every season (VX-1155)', () => {
    engine.seekBudgetMs = 1e9;
    for (const name of YEAR_SCENES) {
        const { seasons } = engine.scenes.find((s) => s.name === name);
        const s = engine.createShow({ scene: name, width: 576, height: 373, seed: 7, fps: 12, dissolveSeconds: 0.5 });
        s.step(1 / 12);
        for (const season of seasons) {
            s.seekYear(season);
            while (s.seeking) s.step(1 / 12);
            const stood = s.yearPhase();
            for (const [width, height] of [[293, 633], [160, 104], [864, 559]]) {
                const r = remakeOf(s, { width, height, seed: 9 });
                const p = r.yearPhase();
                assert.ok(p !== null && apart(p, stood) <= 1e-9, `${name} ${width} × ${height}: stood at ${stood}, remade at ${p}`);
                assert.equal(r.scene, name);
                assert.equal(r.seeking, false, `${name}: standing there, not turned there`);
                assert.equal(r.dissolving, false, `${name}: no dissolve`);
                assert.deepEqual([r.width, r.height], [width, height]);
                r.destroy();
            }
        }
        s.destroy();
    }
    engine.seekBudgetMs = 6;
});

test('a remake mid-turn stands where the turn was going; mid-dissolve, on the scene dissolving in, where it stood (VX-1155)', () => {
    for (const name of YEAR_SCENES) {
        // a turn under way (one slice a step: still running on unseen), and one dissolving in
        for (const budget of [0, 1e9]) {
            engine.seekBudgetMs = budget;
            const s = engine.createShow({ scene: name, width: 576, height: 373, seed: 3, fps: 12, dissolveSeconds: 3 });
            s.step(1 / 12);
            const target = ((Math.floor(s.yearPhase() * 4) + 2.5) / 4) % 1;
            s.seekYear(target);
            s.step(1 / 12);
            s.step(1 / 12);
            assert.equal(s.seeking, true, `${name}: turning`);
            const r = remakeOf(s, { width: 293, height: 633, seed: 5 });
            const p = r.yearPhase();
            assert.ok(p !== null && apart(p, target) <= 1e-6, `${name}, a turn ${budget ? 'dissolving in' : 'running on'}: turning to ${target}, remade at ${p}`);
            assert.equal(r.seeking, false, `${name}: nothing left turning`);
            assert.equal(r.dissolving, false);
            r.destroy();
            s.destroy();
        }
        engine.seekBudgetMs = 6;
        // by go (the page's next, previous and strip), and by restart (R: the fresh copy's new point is kept)
        for (const how of ['go', 'restart']) {
            const s = engine.createShow({ scene: how === 'go' ? 'koi-color' : name, width: 576, height: 373, seed: 4, fps: 12, dissolveSeconds: 3 });
            s.step(1 / 12);
            if (how === 'go') s.go(name); else s.restart();
            run(s, 6);
            assert.equal(s.dissolving, true, `${name}: dissolving in by ${how}`);
            const stood = s.yearPhase();
            const r = remakeOf(s, { width: 864, height: 559, seed: 6 });
            const p = r.yearPhase();
            assert.equal(r.scene, name, `${name}: lands on the scene dissolving in`);
            assert.ok(p !== null && apart(p, stood) <= 1e-9, `${name} mid-${how}: stood at ${stood}, remade at ${p}`);
            assert.equal(r.dissolving, false);
            r.destroy();
            s.destroy();
        }
    }
});

// Round 1's F1: a season asked while the last turn still dissolves in waits behind it, and a remake in that window
// stands at the newer ask, where the old show would have gone on to. A module from before the fix remade at the
// landing turn, so on it this fails at its "remade at" line.
test('a remake with a season asked while a turn lands stands at the newer ask (VX-1155)', () => {
    engine.seekBudgetMs = 1e9;
    for (const name of YEAR_SCENES) {
        const s = engine.createShow({ scene: name, width: 576, height: 373, seed: 7, fps: 12, dissolveSeconds: 3 });
        s.step(1 / 12);
        const first = ((Math.floor(s.yearPhase() * 4) + 2.5) / 4) % 1;
        const newer = (first + 0.25) % 1;
        s.seekYear(first);
        s.step(1 / 12);
        assert.equal(s.dissolving, true, `${name}: the turned year dissolving in`);
        s.seekYear(newer);
        assert.equal(s.seeking, true, `${name}: the newer ask waits behind the landing`);
        const r = remakeOf(s, { width: 293, height: 633, seed: 15 });
        const p = r.yearPhase();
        assert.ok(p !== null && apart(p, newer) <= 1e-6, `${name}: remade at ${p}; the newer ask ${newer}, the landing turn ${first}`);
        assert.equal(r.seeking, false, `${name}: nothing left turning`);
        assert.equal(r.dissolving, false);
        r.destroy();
        s.destroy();
    }
    engine.seekBudgetMs = 6;
});

// R-A6: the scenes' clock, run ahead at 8×, survives a remake — the hour the koi pond's light follows (it keeps no
// year, so its picture differs by the hour alone). The remade show is held against a show made fresh at the hour its
// clock should read (the true clock set there), and against one made at the true hour: like the first, unlike the
// second. The speed carries too.
test("a remade show keeps the show's speed and its scenes' clock, run ahead at 8× (VX-1155)", () => {
    const [W, H, W2, H2] = [160, 104, 192, 124];
    const dt = 0.5;
    engine.setClock(UNIX, OFFSET, { frozen: true, twelveHour: true });
    const a = engine.createShow({ scene: 'koi-color', width: W, height: H, seed: 21, fps: 1 });
    a.speed = 8;
    let ahead = 0;
    for (let i = 0; i < 4200; i++) {
        a.step(dt);
        ahead += Math.min(dt * 8, (8 * 2) / 1) - dt; // ShowClock's rule: as far as the scenes went, less the true time
    }
    const b = remakeOf(a, { width: W2, height: H2, seed: 33 });
    a.destroy();
    engine.setClock(UNIX + ahead, OFFSET, { frozen: true, twelveHour: true });
    const there = engine.createShow({ scene: 'koi-color', width: W2, height: H2, seed: 33, fps: 1 });
    there.speed = 8;
    engine.setClock(UNIX, OFFSET, { frozen: true, twelveHour: true });
    const here = engine.createShow({ scene: 'koi-color', width: W2, height: H2, seed: 33, fps: 1 });
    here.speed = 8;
    for (let i = 0; i < 3; i++) {
        engine.setClock(UNIX, OFFSET, { frozen: true, twelveHour: true });
        b.step(dt);
        here.step(dt);
        engine.setClock(UNIX + ahead, OFFSET, { frozen: true, twelveHour: true });
        there.step(dt);
    }
    engine.setClock(UNIX, OFFSET, { frozen: true, twelveHour: true });
    const unlikeThere = differing(b.frame, there.frame), unlikeHere = differing(b.frame, here.frame);
    assert.ok(differing(here.frame, there.frame) > 0.05, `the hour shows (${(ahead / 3600).toFixed(2)} h ahead)`);
    assert.ok(unlikeThere < 0.002 && unlikeHere > 0.05,
        `the remade show's clock: ${(unlikeThere * 100).toFixed(3)}% unlike the hour it should read, ${(unlikeHere * 100).toFixed(1)}% unlike the true hour`);
    assert.equal(b.speed, 8, 'the speed carries');
    for (const s of [b, there, here]) s.destroy();
});

test('the show a remake is asked of is untouched; a refused size leaves it standing; the box is the new one; a destroyed show refuses', () => {
    const a = engine.createShow({ scene: 'valley', ...SMALL, seed: 5 });
    const b = engine.createShow({ scene: 'valley', ...SMALL, seed: 5 });
    a.step(1 / 12);
    b.step(1 / 12);
    const box = { x: 4, y: 5, width: 60, height: 20 };
    const r = a.remake({ width: 160, height: 104, keepClear: box, seed: 2 });
    assert.deepEqual(r.keepClear, box);
    const bare = a.remake({ width: 160, height: 104 });
    assert.equal(bare.keepClear, null, 'none unless given');
    assert.throws(() => a.remake({ width: 63, height: 200 }), RangeError);
    assert.throws(() => a.remake({ width: 200, height: 4097 }), RangeError);
    for (let i = 0; i < 24; i++) {
        a.step(1 / 12);
        b.step(1 / 12);
        assert.equal(hash(a.frame), hash(b.frame), `step ${i + 1}`);
    }
    a.destroy();
    assert.throws(() => a.remake({ width: 160, height: 104 }), Error);
    for (const s of [b, r, bare]) s.destroy();
});

// Guards, green before and after: `createShow` gains nothing (R-A2). An option it does not know — `yearPhase`, which
// was once proposed — changes nothing: without it, or with any value, a show is the seed's own (the same picture).
test('createShow without a yearPhase, or with a non-number, is the seed\'s own; a scene without a year ignores it', () => {
    for (const name of ['valley', 'city', 'reef', 'koi-color']) {
        const frames = [undefined, null, NaN, 'spring'].map((yearPhase) => {
            const s = engine.createShow({ scene: name, ...SMALL, seed: 11, ...(yearPhase === undefined ? {} : { yearPhase }) });
            run(s, 3);
            const h = hash(s.frame);
            s.destroy();
            return h;
        });
        assert.ok(frames.every((h) => h === frames[0]), `${name}: ${frames.join(' ')}`);
    }
    for (const name of ['reef', 'koi-color', 'planets']) {
        const plain = engine.createShow({ scene: name, ...SMALL, seed: 11 });
        const asked = engine.createShow({ scene: name, ...SMALL, seed: 11, yearPhase: 0.6 });
        run(plain, 3);
        run(asked, 3);
        assert.equal(hash(asked.frame), hash(plain.frame), `${name}: no year, nothing placed`);
        assert.equal(asked.yearPhase(), null);
        plain.destroy();
        asked.destroy();
    }
});
