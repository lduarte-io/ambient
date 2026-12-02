// The web build's own tools (VX-1099, ladder round 1): build.sh fails when the Swift build fails (F2) or a
// Foundation import is left in the stage (F15); sizes.mjs fails over its ceiling (F15); folders.mjs reads
// no commented-out scene (F16); compare.mjs never counts a missing or short side as identical (F8), nor a
// longer one, which it calls long (G8).
// Nothing here runs Swift: build.sh is driven with a fake toolchain in a throwaway copy of its tree.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const WEB = fileURLToPath(new URL('..', import.meta.url));
const TOOLS = join(WEB, 'tools');

function put(file, text, mode) {
    mkdirSync(dirname(file), { recursive: true });
    writeFileSync(file, text);
    if (mode) chmodSync(file, mode);
}

/**
 * A throwaway tree shaped like the repo for build.sh: the real build.sh and folders.mjs, stubs for the rest,
 * one scene (Foo) whose source is `sceneSource`, a dist holding "OLD DIST", and a fake toolchain whose
 * `swift build` prints `buildOutput` and exits `buildStatus`, and whose bin path holds a STALE module.
 */
function fakeBuild({ buildStatus, buildOutput, sceneSource = 'import Foundation\nstruct Foo {}\n' }) {
    const root = mkdtempSync(join(tmpdir(), 'ambient-build-'));
    mkdirSync(join(root, 'Web/tools'), { recursive: true });
    copyFileSync(join(WEB, 'build.sh'), join(root, 'Web/build.sh'));
    chmodSync(join(root, 'Web/build.sh'), 0o755);
    copyFileSync(join(TOOLS, 'folders.mjs'), join(root, 'Web/tools/folders.mjs'));
    put(join(root, 'Web/tools/catalog.mjs'), "process.stdout.write('[]\\n');\n");
    put(join(root, 'Web/tools/sizes.mjs'), "console.log('sizes: ' + process.argv[2]);\n");
    put(join(root, 'Web/Kit/SceneRegistry.swift'), 'import AmbientShim\n');
    put(join(root, 'Web/Shim/AmbientShim.swift'), '// the shim\n');
    put(join(root, 'Web/Engine/Exports.swift'), 'import AmbientKit\n');
    put(join(root, 'Web/js/ambient-engine.js'), '// loader\n');
    put(join(root, 'Web/js/ambient-engine.d.ts'), '// types\n');
    put(join(root, 'Web/dist/ambient.wasm'), 'OLD DIST');
    put(join(root, 'Sources/AmbientKit/Web/WebScenes.swift'),
        'import Foundation\n// web-scenes-begin\nWebScene(Foo.self, drawsPointer: true),\n// web-scenes-end\n// web-unlisted-begin\n// web-unlisted-end\n');
    put(join(root, 'Sources/AmbientKit/Scenes/Foo/Foo.swift'), sceneSource);
    put(join(root, 'stale/AmbientEngine.wasm'), 'STALE');
    put(join(root, 'tc/usr/bin/swift'), `#!/bin/bash
for a in "$@"; do [ "$a" = --show-bin-path ] && { echo "${join(root, 'stale')}"; exit 0; }; done
printf '%s\\n' ${buildOutput.map((l) => `'${l}'`).join(' ')}
exit ${buildStatus}
`, 0o755);
    put(join(root, 'tc/usr/bin/llvm-objcopy'), '#!/bin/bash\ncp "$2" "$3"\n', 0o755);
    const r = spawnSync('/bin/bash', [join(root, 'Web/build.sh')], {
        encoding: 'utf8',
        env: { ...process.env, AMBIENT_WASM_TOOLCHAIN: join(root, 'tc'), NODE: process.execPath },
    });
    const dist = readFileSync(join(root, 'Web/dist/ambient.wasm'), 'utf8');
    rmSync(root, { recursive: true, force: true });
    return { status: r.status, out: r.stdout + r.stderr, dist };
}

test('build.sh: a Swift build that fails fails the script and leaves Web/dist alone (F2)', () => {
    const r = fakeBuild({ buildStatus: 1, buildOutput: ['[1/3] Compiling Foo Foo.swift', 'error: cannot find Bar in scope'] });
    assert.notEqual(r.status, 0, `exit ${r.status}\n${r.out}`);
    assert.equal(r.dist, 'OLD DIST', 'the previous module is not shipped as new');
    assert.match(r.out, /error: cannot find Bar/, "swift's own lines still show");
});

test('build.sh: a Swift build that succeeds ships its module, even when every line it prints is filtered', () => {
    const r = fakeBuild({ buildStatus: 0, buildOutput: ['[1/3] Compiling Foo Foo.swift', '[2/3] Emitting module Foo'] });
    assert.equal(r.status, 0, r.out);
    assert.equal(r.dist, 'STALE', 'the module the (fake) build left is stripped into Web/dist');
});

test('build.sh: any Foundation import the rewrite leaves in the stage fails the build before Swift runs (F15)', () => {
    for (const line of ['@preconcurrency import Foundation', 'import struct Foundation.Date', 'import FoundationEssentials', '  import Foundation // a note']) {
        const r = fakeBuild({ buildStatus: 0, buildOutput: [], sceneSource: `${line}\nstruct Foo {}\n` });
        assert.notEqual(r.status, 0, `${line}: exit ${r.status}\n${r.out}`);
        assert.match(r.out, /Foundation/, line);
        assert.match(r.out, /Foo\.swift/, `${line}: the file is named`);
        assert.equal(r.dist, 'OLD DIST', line);
    }
    // a string or a comment that says "import Foundation" is not an import
    const ok = fakeBuild({ buildStatus: 0, buildOutput: [], sceneSource: 'struct Foo {\n    let lines = [\n        "import Foundation",\n    ]\n}\n// import Foundation\n' });
    assert.equal(ok.status, 0, ok.out);
});

test('sizes.mjs: over its brotli ceiling it fails, under it it passes (F15)', () => {
    const dir = mkdtempSync(join(tmpdir(), 'ambient-sizes-'));
    const file = join(dir, 'x.wasm');
    writeFileSync(file, randomBytes(64 * 1024)); // incompressible: about 0.06 MB brotli'd
    const over = spawnSync(process.execPath, [join(TOOLS, 'sizes.mjs'), file, '0.01'], { encoding: 'utf8' });
    assert.notEqual(over.status, 0, over.stdout + over.stderr);
    assert.match(over.stderr, /ceiling/);
    const under = spawnSync(process.execPath, [join(TOOLS, 'sizes.mjs'), file], { encoding: 'utf8' });
    assert.equal(under.status, 0, under.stdout + under.stderr);
    assert.match(under.stdout, /brotli/);
    rmSync(dir, { recursive: true, force: true });
});

test('folders.mjs: a commented-out scene line is not carried (F16)', () => {
    const kit = mkdtempSync(join(tmpdir(), 'ambient-kit-'));
    put(join(kit, 'Web/WebScenes.swift'), [
        '// web-scenes-begin',
        'WebScene(Foo.self, drawsPointer: true),',
        '// WebScene(Gone.self, drawsPointer: true),   (parked for later; its folder is gone)',
        '/* WebScene(AlsoGone.self, drawsPointer: true), */',
        '// web-scenes-end',
        '// web-unlisted-begin',
        '// web-unlisted-end',
    ].join('\n'));
    put(join(kit, 'Scenes/Foo/Foo.swift'), 'struct Foo {}\n');
    put(join(kit, 'Scenes/Other/Other.swift'), 'struct Other {}\n');
    const r = spawnSync(process.execPath, [join(TOOLS, 'folders.mjs'), kit], { encoding: 'utf8' });
    rmSync(kit, { recursive: true, force: true });
    assert.equal(r.status, 0, r.stderr);
    assert.deepEqual(r.stdout.trim().split('\n'), ['Foo']);
});

test('compare.mjs: a missing or short module side is never "identical" (F8), nor a longer one, which is called long (G8)', () => {
    const mac = mkdtempSync(join(tmpdir(), 'ambient-mac-'));
    const wasm = mkdtempSync(join(tmpdir(), 'ambient-wasm-'));
    const lines = (n) => Array.from({ length: n }, (_, i) => `${i + 1} ${String(i).padStart(8, '0')}`).join('\n') + '\n';
    for (const c of ['same-1-64x64', 'short-1-64x64', 'long-1-64x64', 'missing-1-64x64']) writeFileSync(join(mac, `${c}.hashes`), lines(5));
    writeFileSync(join(wasm, 'same-1-64x64.hashes'), lines(5));
    writeFileSync(join(wasm, 'short-1-64x64.hashes'), lines(3)); // a run that stopped part-way
    writeFileSync(join(wasm, 'long-1-64x64.hashes'), lines(7)); // a module side with more steps than the Mac's
    const run = (w) => spawnSync(process.execPath, [join(TOOLS, 'compare.mjs'), mac, w], { encoding: 'utf8' });
    const r = run(wasm);
    assert.equal(r.status, 0, r.stderr);
    assert.match(r.stdout, /^1 of 4 cases identical at every step\.$/m, r.stdout);
    assert.match(r.stdout, /\| missing-1-64x64 \| missing \|/);
    assert.match(r.stdout, /\| short-1-64x64 \| short at step 4 \|/);
    assert.match(r.stdout, /\| long-1-64x64 \| long \(7 steps of 5\) \|/, r.stdout);
    assert.match(r.stdout, /\| same-1-64x64 \| same \(all 5\) \|/);
    // an empty module side: nothing is identical
    const empty = mkdtempSync(join(tmpdir(), 'ambient-empty-'));
    assert.match(run(empty).stdout, /^0 of 4 cases identical at every step\.$/m);
    for (const d of [mac, wasm, empty]) rmSync(d, { recursive: true, force: true });
});
