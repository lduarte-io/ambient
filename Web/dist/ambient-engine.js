// ambient-engine.js — Ambient's scenes in a web page (VX-1099).
//
// Loads ambient.wasm (Ambient's own Swift scene code compiled to WebAssembly: a WASI preview-1 reactor) and
// hands out shows: each one is Ambient's Director running one scene at a size, whose frame is RGBA bytes
// to put on a canvas. Plain ES module, no dependency; works in browsers and in Node 22. The contract is
// ambient-engine.d.ts; Web/README.md says how it is built and measured.
//
//   import { loadAmbient } from './ambient-engine.js';
//   const engine = await loadAmbient(new URL('./ambient.wasm', import.meta.url));
//   const show = engine.createShow({ scene: 'koi-color', width: 288, height: 187 });
//   show.step(1 / 12);
//   ctx.putImageData(new ImageData(show.frame, show.width, show.height), 0, 0);
//
// Nothing here touches the network (but fetching the module when given its URL) or a file.

const ERRNO_SUCCESS = 0;
const ERRNO_BADF = 8;
const ERRNO_INVAL = 28;
const ERRNO_NOSYS = 52;

/** Node's file reader, for the Node-only roads below. The specifier is a variable so a bundler (Vite) never
 *  tries to resolve it for a browser, where these roads cannot run. */
const NODE_FS = 'node:fs/promises';
const nodeReadFile = async () => (await import(/* @vite-ignore */ NODE_FS)).readFile;

/** A minimal WASI preview-1: clocks, randomness, stdout/stderr to the console, and nothing else. */
function wasiImports(memory) {
    const view = () => new DataView(memory().buffer);
    const decoder = new TextDecoder();
    const pending = { 1: '', 2: '' };
    const now = typeof performance !== 'undefined' && performance.now
        ? () => performance.timeOrigin + performance.now()
        : () => Date.now();
    const mono = typeof performance !== 'undefined' && performance.now ? () => performance.now() : () => Date.now();
    const random = (bytes) => {
        const c = globalThis.crypto;
        for (let i = 0; i < bytes.length; i += 65536) {
            const part = bytes.subarray(i, Math.min(bytes.length, i + 65536));
            if (c && c.getRandomValues) c.getRandomValues(part);
            else for (let k = 0; k < part.length; k++) part[k] = (Math.random() * 256) | 0;
        }
    };
    const known = {
        args_sizes_get(argc, bufSize) { const v = view(); v.setUint32(argc, 0, true); v.setUint32(bufSize, 0, true); return ERRNO_SUCCESS; },
        args_get() { return ERRNO_SUCCESS; },
        environ_sizes_get(count, bufSize) { const v = view(); v.setUint32(count, 0, true); v.setUint32(bufSize, 0, true); return ERRNO_SUCCESS; },
        environ_get() { return ERRNO_SUCCESS; },
        clock_res_get(id, out) { view().setBigUint64(out, 1000n, true); return ERRNO_SUCCESS; },
        clock_time_get(id, precision, out) {
            const ms = id === 0 ? now() : mono(); // 0 realtime; 1 monotonic (and the CPU-time clocks)
            view().setBigUint64(out, BigInt(Math.floor(ms * 1e6)), true);
            return ERRNO_SUCCESS;
        },
        random_get(buf, len) { random(new Uint8Array(memory().buffer, buf, len)); return ERRNO_SUCCESS; },
        fd_write(fd, iovs, iovsLen, nwritten) {
            if (fd !== 1 && fd !== 2) return ERRNO_BADF;
            const v = view();
            let total = 0, text = '';
            for (let i = 0; i < iovsLen; i++) {
                const ptr = v.getUint32(iovs + i * 8, true), len = v.getUint32(iovs + i * 8 + 4, true);
                text += decoder.decode(new Uint8Array(memory().buffer, ptr, len), { stream: true });
                total += len;
            }
            const lines = (pending[fd] + text).split('\n');
            pending[fd] = lines.pop();
            for (const line of lines) (fd === 1 ? console.log : console.error)(`[ambient] ${line}`);
            v.setUint32(nwritten, total, true);
            return ERRNO_SUCCESS;
        },
        fd_fdstat_get(fd, out) {
            if (fd > 2) return ERRNO_BADF;
            const v = view();
            v.setUint8(out, 2); // a character device
            v.setUint16(out + 2, 0, true);
            v.setBigUint64(out + 8, 0n, true);
            v.setBigUint64(out + 16, 0n, true);
            return ERRNO_SUCCESS;
        },
        fd_prestat_get() { return ERRNO_BADF; }, // no preopened directories: libc stops looking
        fd_prestat_dir_name() { return ERRNO_BADF; },
        fd_close(fd) { return fd > 2 ? ERRNO_BADF : ERRNO_SUCCESS; },
        fd_seek() { return ERRNO_BADF; },
        fd_read() { return ERRNO_BADF; },
        sched_yield() { return ERRNO_SUCCESS; },
        proc_exit(code) { throw new Error(`ambient.wasm exited (${code})`); },
    };
    // Anything else the module imports answers "not supported" (every WASI call returns an errno).
    return new Proxy(known, { get: (t, name) => (name in t ? t[name] : () => ERRNO_NOSYS) });
}

async function instantiate(wasm, imports) {
    if (wasm instanceof WebAssembly.Module) return WebAssembly.instantiate(wasm, imports);
    if (typeof wasm === 'string' || wasm instanceof URL) {
        const node = typeof process !== 'undefined' && !!process.versions?.node && !globalThis.location;
        if (node && typeof wasm === 'string' && !/^[a-z][a-z0-9+.-]*:/i.test(wasm)) {
            // Node, a plain path: read it (relative to the working directory).
            const readFile = await nodeReadFile();
            return (await WebAssembly.instantiate(await readFile(wasm), imports)).instance;
        }
        const url = wasm instanceof URL ? wasm : new URL(wasm, globalThis.location?.href);
        if (url.protocol === 'file:' && node) {
            const readFile = await nodeReadFile();
            return (await WebAssembly.instantiate(await readFile(url), imports)).instance;
        }
        wasm = fetch(url);
    }
    if (wasm && typeof wasm.then === 'function') wasm = await wasm;
    if (typeof Response !== 'undefined' && wasm instanceof Response) {
        if (!wasm.ok) throw new Error(`ambient.wasm: HTTP ${wasm.status}`);
        if (WebAssembly.instantiateStreaming) {
            try {
                return (await WebAssembly.instantiateStreaming(wasm.clone(), imports)).instance;
            } catch (e) {
                // Most often a server sending the wrong Content-Type; the bytes themselves still load.
                if (!(e instanceof TypeError)) throw e;
            }
        }
        return (await WebAssembly.instantiate(await wasm.arrayBuffer(), imports)).instance;
    }
    if (wasm instanceof ArrayBuffer || ArrayBuffer.isView(wasm)) {
        return (await WebAssembly.instantiate(wasm, imports)).instance;
    }
    throw new TypeError('loadAmbient: give it the module as a URL, a Response, or its bytes');
}

function visitorTwelveHour() {
    try {
        const hc = new Intl.DateTimeFormat(undefined, { hour: 'numeric' }).resolvedOptions().hourCycle;
        if (hc) return hc === 'h11' || hc === 'h12';
        return /am|pm/i.test(new Date(2000, 0, 1, 13).toLocaleTimeString());
    } catch { return true; }
}

/** A box to keep clear, as the contract takes it: null, or { x, y, width, height } in scene pixels with
 *  numbers in it and some area; anything else keeps nothing clear (null). Frozen, so the show's copy is its own. */
function keepClearBox(b) {
    if (b === undefined || b === null || typeof b !== 'object') return null;
    const x = Number(b.x), y = Number(b.y), width = Number(b.width), height = Number(b.height);
    if (![x, y, width, height].every(Number.isFinite) || !(width > 0 && height > 0)) return null;
    return Object.freeze({ x, y, width, height });
}

function randomSeed() {
    const b = new Uint32Array(2);
    if (globalThis.crypto?.getRandomValues) globalThis.crypto.getRandomValues(b);
    else { b[0] = Math.random() * 2 ** 32; b[1] = Math.random() * 2 ** 32; }
    return (BigInt(b[1]) << 32n) | BigInt(b[0]) || 1n;
}

/**
 * Loads the module and returns the engine. `wasm`: the module's URL (or a string resolved against the
 * page), a fetch Response or its promise, or the module's bytes.
 */
export async function loadAmbient(wasm) {
    let instance = null;
    const memory = () => instance.exports.memory;
    instance = await instantiate(wasm, { wasi_snapshot_preview1: wasiImports(memory) });
    const x = instance.exports;
    x._initialize?.();

    // The calls first, then the buffer: a call may grow the memory (which detaches the old buffer).
    const catalogAt = x.ambient_catalog() >>> 0, catalogLength = x.ambient_catalog_length();
    const catalogText = new TextDecoder().decode(new Uint8Array(memory().buffer, catalogAt, catalogLength));
    const all = JSON.parse(catalogText).map((s, index) => ({ ...s, index }));
    const byName = new Map(all.map((s) => [s.name, s]));
    const scenes = Object.freeze(all.filter((s) => s.listed).map((s) => Object.freeze({
        name: s.name, title: s.title, group: s.group, color: s.color, seasonal: s.seasonal, drawsPointer: s.drawsPointer,
        ...(Array.isArray(s.seasons) ? { seasons: Object.freeze([...s.seasons]) } : {}),
    })));

    const finalizer = typeof FinalizationRegistry !== 'undefined'
        ? new FinalizationRegistry((handle) => x.ambient_show_destroy(handle)) : null;

    let seekBudget = 6;
    const minSide = x.ambient_min_side(), maxSide = x.ambient_max_side();
    const engine = {
        scenes,
        minSide,
        maxSide,
        setClock(unixSeconds, utcOffsetSeconds, options = {}) {
            const off = Number.isFinite(utcOffsetSeconds) ? Math.round(utcOffsetSeconds) : 0;
            x.ambient_set_clock(Number(unixSeconds), off, Number.isFinite(utcOffsetSeconds) ? 1 : 0, options.frozen ? 0 : 1);
            if (typeof options.twelveHour === 'boolean') x.ambient_set_twelve_hour(options.twelveHour ? 1 : 0);
        },
        createShow(o) {
            const info = byName.get(o?.scene);
            if (!info) throw new Error(`ambient: no scene "${o?.scene}" (scenes: ${scenes.map((s) => s.name).join(', ')})`);
            const { width, height } = showSize(o);
            const seed = showSeed(o.seed);
            const box = keepClearBox(o.keepClear);
            const handle = x.ambient_show_create(info.index, width, height, seed,
                o.dissolveSeconds ?? NaN, o.fps ?? NaN,
                box?.x ?? NaN, box?.y ?? NaN, box?.width ?? NaN, box?.height ?? NaN);
            if (!handle) throw new Error('ambient: the module could not make that show');
            return makeShow(handle, width, height, box);
        },
        /** Shows alive in the module (for tests). */
        get liveShows() { return x.ambient_live_shows(); },
        /** The module's memory in bytes (it grows, never shrinks; for tests). */
        get memoryBytes() { return memory().buffer.byteLength; },
        /** The most a seek may spend running a scene on in one step, in ms (default 6). */
        get seekBudgetMs() { return seekBudget; },
        set seekBudgetMs(ms) {
            if (Number.isFinite(ms) && ms >= 0) { seekBudget = ms; x.ambient_set_seek_budget(ms); }
        },
    };

    /** A show's size as the contract takes it: whole scene pixels, `minSide … maxSide` each way, else a RangeError. */
    function showSize(o) {
        const width = Math.floor(o?.width), height = Math.floor(o?.height);
        if (!(width >= minSide && height >= minSide && width <= maxSide && height <= maxSide)) {
            throw new RangeError(`ambient: a show is ${minSide} to ${maxSide} scene pixels each way (asked ${o?.width} × ${o?.height})`);
        }
        return { width, height };
    }

    /** A seed as the contract takes it: a bigint or a number, else random. */
    function showSeed(seed) {
        return seed === undefined || seed === null ? randomSeed() : BigInt.asUintN(64, BigInt(seed));
    }

    function makeShow(handle, width, height, keepClear) {
        let alive = true;
        let buffer = null, view = null;
        const ptr = x.ambient_show_frame(handle) >>> 0;
        const empty = new Uint8ClampedArray(0);
        const show = {
            width, height,
            step(dt) { if (alive) x.ambient_show_step(handle, Number(dt)); },
            get frame() {
                if (!alive) return empty;
                const b = memory().buffer;
                if (b !== buffer) { buffer = b; view = new Uint8ClampedArray(b, ptr, width * height * 4); }
                return view;
            },
            get scene() { return alive ? all[x.ambient_show_scene(handle)]?.name ?? null : null; },
            get dissolving() { return alive && x.ambient_show_dissolving(handle) !== 0; },
            go(scene) {
                const info = byName.get(scene);
                if (!info) throw new Error(`ambient: no scene "${scene}"`);
                if (alive) x.ambient_show_go(handle, info.index);
            },
            restart() { if (alive) x.ambient_show_restart(handle); },
            get speed() { return alive ? x.ambient_show_speed(handle) : 1; },
            set speed(v) { if (alive) x.ambient_show_set_speed(handle, Number(v)); },
            pointerMoved(px, py) { if (alive) x.ambient_show_pointer_moved(handle, Number(px), Number(py)); },
            pointerLeft() { if (alive) x.ambient_show_pointer_left(handle); },
            pointerClicked(px, py) { if (alive) x.ambient_show_pointer_clicked(handle, Number(px), Number(py)); },
            yearPhase() {
                if (!alive) return null;
                const p = x.ambient_show_year_phase(handle);
                return p < 0 ? null : p;
            },
            seekYear(phase) { if (alive) x.ambient_show_seek_year(handle, Number(phase)); },
            /** This show at another size: a NEW show, built as Ambient rebuilds its picture (the contract says
             *  what carries). This show is untouched, and stays alive until it is destroyed. */
            remake(o) {
                if (!alive) throw new Error('ambient: a destroyed show cannot be remade');
                const size = showSize(o);
                const box = keepClearBox(o.keepClear);
                const made = x.ambient_show_remake(handle, size.width, size.height, showSeed(o.seed),
                    box?.x ?? NaN, box?.y ?? NaN, box?.width ?? NaN, box?.height ?? NaN);
                if (!made) throw new Error('ambient: the module could not remake that show');
                return makeShow(made, size.width, size.height, box);
            },
            /** The box the scenes keep clear of as they are built (read at a go, a restart, a seek that
             *  builds afresh); setting it moves nothing already on screen. */
            get keepClear() { return keepClear; },
            set keepClear(b) {
                keepClear = keepClearBox(b);
                if (alive) x.ambient_show_set_keep_clear(handle, keepClear?.x ?? NaN, keepClear?.y ?? NaN,
                    keepClear?.width ?? NaN, keepClear?.height ?? NaN);
            },
            get seeking() { return alive && x.ambient_show_seeking(handle) !== 0; },
            get destroyed() { return !alive; },
            destroy() {
                if (!alive) return;
                alive = false;
                finalizer?.unregister(show);
                x.ambient_show_destroy(handle);
                buffer = view = null;
            },
        };
        finalizer?.register(show, handle, show);
        return show;
    }

    // The visitor's clock, zone and clock style until the page says otherwise.
    engine.setClock(Date.now() / 1000, -new Date().getTimezoneOffset() * 60, { twelveHour: visitorTwelveHour() });
    return engine;
}
