import AmbientKit

// The WebAssembly module's exports (VX-1099): a flat C-ABI door over the glue (`WebShow`, `WebEngine`,
// Sources/AmbientKit/Web/). `Web/ambient-engine.js` is their only caller; the page never sees them.
// Shows are handles (1 …; 0 is none), scenes are indices into `ambient_catalog`'s array (the listed
// scenes in the play order, then the unlisted). Numbers that mean "the default" arrive as NaN.
//
// The module is a WASI reactor: `_initialize` once, then these, in any order, on one thread.

nonisolated(unsafe) private var shows: [WebShow?] = []
nonisolated(unsafe) private var catalogBytes: UnsafeMutablePointer<UInt8>?
nonisolated(unsafe) private var catalogCount: Int32 = 0

private func show(_ h: Int32) -> WebShow? {
    let i = Int(h) - 1
    guard i >= 0, i < shows.count else { return nil }
    return shows[i]
}

private func scene(_ index: Int32) -> String? {
    let all = WebScenes.all
    let i = Int(index)
    return i >= 0 && i < all.count ? all[i].name : nil
}

private func value(_ d: Double) -> Double? { d.isNaN ? nil : d }

// MARK: The catalog

private func ensureCatalog() {
    guard catalogBytes == nil else { return }
    let bytes = Array(WebScenes.catalogJSON(includeUnlisted: true).utf8)
    let p = UnsafeMutablePointer<UInt8>.allocate(capacity: bytes.count + 1)
    p.initialize(from: bytes, count: bytes.count)
    p[bytes.count] = 0
    catalogBytes = p
    catalogCount = Int32(bytes.count)
}

/// The catalog as UTF-8 JSON (`WebScenes.catalogJSON`), `ambient_catalog_length` bytes.
@_expose(wasm, "ambient_catalog")
@_cdecl("ambient_catalog")
public func ambientCatalog() -> UnsafeMutablePointer<UInt8>? {
    ensureCatalog()
    return catalogBytes
}

@_expose(wasm, "ambient_catalog_length")
@_cdecl("ambient_catalog_length")
public func ambientCatalogLength() -> Int32 {
    ensureCatalog()
    return catalogCount
}

// MARK: The engine

/// The true time and the visitor's zone: `unixSeconds` now, `utcOffset` seconds east of UTC (`hasOffset`
/// 0: the machine's zone); `follows` 1 runs the clock on with the machine's, 0 holds it there.
@_expose(wasm, "ambient_set_clock")
@_cdecl("ambient_set_clock")
public func ambientSetClock(_ unixSeconds: Double, _ utcOffset: Int32, _ hasOffset: Int32, _ follows: Int32) {
    WebEngine.shared.setClock(unixSeconds: unixSeconds, utcOffsetSeconds: hasOffset != 0 ? Int(utcOffset) : nil,
                              follows: follows != 0)
}

/// 1 = 12-hour clocks, 0 = 24-hour, -1 = the module's default.
@_expose(wasm, "ambient_set_twelve_hour")
@_cdecl("ambient_set_twelve_hour")
public func ambientSetTwelveHour(_ v: Int32) {
    WebEngine.shared.twelveHour = v < 0 ? nil : v != 0
}

/// The most a seek runs a scene on in one step, in milliseconds (default 6).
@_expose(wasm, "ambient_set_seek_budget")
@_cdecl("ambient_set_seek_budget")
public func ambientSetSeekBudget(_ ms: Double) {
    if ms.isFinite, ms >= 0 { WebEngine.shared.seekBudgetMilliseconds = ms }
}

/// The smallest and largest side of a show, in scene pixels.
@_expose(wasm, "ambient_min_side")
@_cdecl("ambient_min_side")
public func ambientMinSide() -> Int32 { Int32(WebShow.minimumSide) }

@_expose(wasm, "ambient_max_side")
@_cdecl("ambient_max_side")
public func ambientMaxSide() -> Int32 { Int32(WebShow.maximumSide) }

/// How many shows are alive (the tests' leak check).
@_expose(wasm, "ambient_live_shows")
@_cdecl("ambient_live_shows")
public func ambientLiveShows() -> Int32 {
    Int32(shows.reduce(0) { $0 + ($1 == nil ? 0 : 1) })
}

// MARK: Shows

/// `kx … kh`: the box to keep clear, in scene pixels (a NaN width, or any non-number or no area: none).
@_expose(wasm, "ambient_show_create")
@_cdecl("ambient_show_create")
public func ambientShowCreate(_ sceneIndex: Int32, _ width: Int32, _ height: Int32, _ seed: UInt64,
                              _ dissolveSeconds: Double, _ fps: Double,
                              _ kx: Double, _ ky: Double, _ kw: Double, _ kh: Double) -> Int32 {
    guard let name = scene(sceneIndex), width > 0, height > 0,
          let s = WebShow(scene: name, size: PixelSize(width: Int(width), height: Int(height)), seed: seed,
                          dissolveSeconds: value(dissolveSeconds), fps: value(fps),
                          keepClear: SceneBox.valid(x: kx, y: ky, width: kw, height: kh)) else { return 0 }
    return adopt(s)
}

/// A NEW show: show `h` at another size (`WebShow.remake`: the Director's rebuild), from `seed`, with the box
/// `kx … kh` to keep clear (as `ambient_show_create` reads it). 0 when the show is gone or the size refused;
/// show `h` is untouched either way.
@_expose(wasm, "ambient_show_remake")
@_cdecl("ambient_show_remake")
public func ambientShowRemake(_ h: Int32, _ width: Int32, _ height: Int32, _ seed: UInt64,
                              _ kx: Double, _ ky: Double, _ kw: Double, _ kh: Double) -> Int32 {
    guard let old = show(h), width > 0, height > 0,
          let s = old.remake(size: PixelSize(width: Int(width), height: Int(height)), seed: seed,
                             keepClear: SceneBox.valid(x: kx, y: ky, width: kw, height: kh)) else { return 0 }
    return adopt(s)
}

/// A show's handle: the first free slot, else a new one.
private func adopt(_ s: WebShow) -> Int32 {
    if let free = shows.firstIndex(where: { $0 == nil }) {
        shows[free] = s
        return Int32(free + 1)
    }
    shows.append(s)
    return Int32(shows.count)
}

@_expose(wasm, "ambient_show_destroy")
@_cdecl("ambient_show_destroy")
public func ambientShowDestroy(_ h: Int32) {
    let i = Int(h) - 1
    guard i >= 0, i < shows.count else { return }
    shows[i] = nil
}

/// The box to keep clear from now on (read as scenes are built; moves nothing on screen). NaN: none.
@_expose(wasm, "ambient_show_set_keep_clear")
@_cdecl("ambient_show_set_keep_clear")
public func ambientShowSetKeepClear(_ h: Int32, _ x: Double, _ y: Double, _ w: Double, _ hgt: Double) {
    show(h)?.keepClear = SceneBox.valid(x: x, y: y, width: w, height: hgt)
}

@_expose(wasm, "ambient_show_step")
@_cdecl("ambient_show_step")
public func ambientShowStep(_ h: Int32, _ dt: Double) {
    show(h)?.step(dt: dt)
}

/// The RGBA frame's address in the module's memory (width × height × 4 bytes).
@_expose(wasm, "ambient_show_frame")
@_cdecl("ambient_show_frame")
public func ambientShowFrame(_ h: Int32) -> UnsafeMutablePointer<UInt8>? {
    show(h)?.rgba.baseAddress
}

@_expose(wasm, "ambient_show_scene")
@_cdecl("ambient_show_scene")
public func ambientShowScene(_ h: Int32) -> Int32 {
    guard let s = show(h) else { return -1 }
    return Int32(WebScenes.all.firstIndex { $0.name == s.sceneName } ?? -1)
}

@_expose(wasm, "ambient_show_dissolving")
@_cdecl("ambient_show_dissolving")
public func ambientShowDissolving(_ h: Int32) -> Int32 {
    show(h)?.dissolving == true ? 1 : 0
}

@_expose(wasm, "ambient_show_seeking")
@_cdecl("ambient_show_seeking")
public func ambientShowSeeking(_ h: Int32) -> Int32 {
    show(h)?.seeking == true ? 1 : 0
}

@_expose(wasm, "ambient_show_go")
@_cdecl("ambient_show_go")
public func ambientShowGo(_ h: Int32, _ sceneIndex: Int32) {
    guard let name = scene(sceneIndex) else { return }
    show(h)?.go(name)
}

@_expose(wasm, "ambient_show_restart")
@_cdecl("ambient_show_restart")
public func ambientShowRestart(_ h: Int32) {
    show(h)?.restart()
}

@_expose(wasm, "ambient_show_speed")
@_cdecl("ambient_show_speed")
public func ambientShowSpeed(_ h: Int32) -> Double {
    show(h)?.speed ?? 1
}

@_expose(wasm, "ambient_show_set_speed")
@_cdecl("ambient_show_set_speed")
public func ambientShowSetSpeed(_ h: Int32, _ v: Double) {
    show(h)?.speed = v
}

@_expose(wasm, "ambient_show_pointer_moved")
@_cdecl("ambient_show_pointer_moved")
public func ambientShowPointerMoved(_ h: Int32, _ x: Double, _ y: Double) {
    show(h)?.pointerMoved(x: x, y: y)
}

@_expose(wasm, "ambient_show_pointer_left")
@_cdecl("ambient_show_pointer_left")
public func ambientShowPointerLeft(_ h: Int32) {
    show(h)?.pointerLeft()
}

@_expose(wasm, "ambient_show_pointer_clicked")
@_cdecl("ambient_show_pointer_clicked")
public func ambientShowPointerClicked(_ h: Int32, _ x: Double, _ y: Double) {
    show(h)?.pointerClicked(x: x, y: y)
}

/// The year's phase, 0 ..< 1, or -1 when the scene keeps none.
@_expose(wasm, "ambient_show_year_phase")
@_cdecl("ambient_show_year_phase")
public func ambientShowYearPhase(_ h: Int32) -> Double {
    show(h)?.yearPhase() ?? -1
}

@_expose(wasm, "ambient_show_seek_year")
@_cdecl("ambient_show_seek_year")
public func ambientShowSeekYear(_ h: Int32, _ phase: Double) {
    show(h)?.seekYear(phase)
}
