import AmbientKit
import AppKit
import QuartzCore

// The host's clocks and watchers: the frame clock, the stage poll, the weather, the signals, the pause
// while nobody can see it — and each frame: the scenes' clock, the Director, the image on the layer.

extension Host {
    @discardableResult
    func repeating(_ interval: Double, _ body: @escaping @MainActor (Host) -> Void) -> Timer {
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if let self { body(self) } }
        }
        t.tolerance = interval * 0.1
        RunLoop.main.add(t, forMode: .common)
        timers.append(t)
        return t
    }

    /// The frame clock at the config's frame rate, replacing the one running. The simulation steps by
    /// the real time between frames, so a new rate changes only how often the picture is drawn.
    func startFrameClock() {
        if let old = frameTimer {
            old.invalidate()
            timers.removeAll { $0 === old }
        }
        frameTimer = repeating(1 / config.fps) { $0.tick() }
    }

    func installWatchers() {
        // Rail 2: the stage, with the mid-write grace (StageWatch) — and, on the same beat, the command
        // road's requests (`bin/ambient prev|scene|queue`) and the panel's live line.
        repeating(0.25) { host in
            let v = StageClaim.read(lockDirectory: host.options.stageDir, allowedClaimant: host.options.allowClaimant)
            // A walk's or a test's app has just come forward: the show goes and leaves focus with it.
            if host.stageWatch.mustGo(after: v, at: CACurrentMediaTime()) { return host.finish("stage \(v.summary)", cause: .stageClaim) }
            host.answerAsk()
            host.refreshPanel()
        }
        // The temperature (off unless she turned it on): the service asks at most every fifteen minutes.
        repeating(30) { host in
            if host.paused.isEmpty { host.weather.tick() }
        }
        // Signals: off (TERM/INT/HUP) and next (USR1).
        for sig in [SIGTERM, SIGINT, SIGHUP, SIGUSR1] {
            signal(sig, SIG_IGN)
            let src = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            src.setEventHandler { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if sig == SIGUSR1 {
                        self.showNext(by: "signal")
                    } else {
                        self.finish("signal \(sig == SIGTERM ? "TERM" : sig == SIGINT ? "INT" : "HUP")")
                    }
                }
            }
            src.resume()
            signals.append(src)
        }
        // Pause drawing while nobody could see it.
        let ws = NSWorkspace.shared.notificationCenter
        for (name, key, on) in [(NSWorkspace.screensDidSleepNotification, "display", true),
                                (NSWorkspace.screensDidWakeNotification, "display", false),
                                (NSWorkspace.sessionDidResignActiveNotification, "session", true),
                                (NSWorkspace.sessionDidBecomeActiveNotification, "session", false)] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setPaused(key, on) }
            }
        }
        let dnc = DistributedNotificationCenter.default()
        for (name, on) in [("com.apple.screenIsLocked", true), ("com.apple.screenIsUnlocked", false)] {
            dnc.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setPaused("lock", on) }
            }
        }
    }

    func setPaused(_ reason: String, _ on: Bool) {
        let was = !paused.isEmpty
        if on { paused.insert(reason) } else { paused.remove(reason) }
        if was != !paused.isEmpty {
            journal.line(paused.isEmpty ? "RESUME" : "PAUSE   \(reason)")
            lastFrame = CACurrentMediaTime()
        }
    }

    // MARK: Frames

    func tick() {
        guard paused.isEmpty, !finished else { return }
        let now = CACurrentMediaTime()
        renderFrame(dt: now - lastFrame)
        lastFrame = now
    }

    func renderFrame(dt: Double) {
        guard let director else { return }
        // The scenes' wall clock runs at the show's speed (ShowClock), fed the same real seconds as the
        // Director, just before it (its header's one call), and capped by the Director's own rule.
        AmbientEnvironment.shared.advanceShowClock(realSeconds: dt, speed: director.speed, fps: director.config.fps)
        director.step(dt: dt)
        guard let img = reusableImage(director.frame32) else { return }
        // Rail 8: a slow orbit of up to ~2.5 points, in whole device pixels.
        let t = CACurrentMediaTime() - launched
        let ox = (sin(t * 2 * .pi / 420) * 2.5 * 2).rounded() / 2
        let oy = (sin(t * 2 * .pi / 660 + 1.3) * 2.5 * 2).rounded() / 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        imageLayer.contents = img
        imageLayer.frame.origin = CGPoint(x: layerOrigin.x + ox, y: layerOrigin.y + oy)
        CATransaction.commit()
        if director.currentName != shownScene {
            if !shownScene.isEmpty { journal.line("SCENE   \(director.currentName)") }
            shownScene = director.currentName
            if isUp { writeState() }
        }
    }

    /// The Director's 32-bit frame as an image, copied into one of three reused buffers (no pixel memory
    /// is allocated per frame; the image and its data provider are new each frame). Tagged sRGB: that is
    /// what a colour scene's palette means, and black and white are the same in every space.
    func reusableImage(_ frame: UnsafeMutableBufferPointer<UInt32>) -> CGImage? {
        let count = sceneSize.count
        guard frame.count == count else { return nil } // never copy past a buffer (they change together)
        if frameBuffers?.byteCount != count * 4 { frameBuffers = FrameBuffers(byteCount: count * 4) }
        guard let set = frameBuffers else { return nil }
        let buf = set.take()
        buf.copyMemory(from: UnsafeRawPointer(frame.baseAddress!), byteCount: count * 4)
        // The image holds its set of buffers until the image itself goes (a retain, not an allocation).
        // Should the provider ever fail to be made, that one retain is simply never given back.
        let info = Unmanaged.passRetained(set).toOpaque()
        guard let provider = CGDataProvider(dataInfo: info, data: buf, size: count * 4, releaseData: { info, _, _ in
            if let info { Unmanaged<FrameBuffers>.fromOpaque(info).release() }
        }) else { return nil }
        return CGImage(width: sceneSize.width, height: sceneSize.height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: sceneSize.width * 4, space: frameColorSpace,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// Three frame buffers the layer's images point into, reused in turn (no allocation per frame). Core
/// Animation copies an image's bits at commit; three keeps a margin — never cut this to one. Every image
/// made from a set holds the set (its data provider retains it), so a set retired by a new pixel size is
/// freed only once no image still points into it.
final class FrameBuffers: @unchecked Sendable {
    let byteCount: Int
    private let buffers: [UnsafeMutableRawPointer]
    private var next = 0

    init(byteCount: Int) {
        self.byteCount = byteCount
        buffers = (0..<3).map { _ in UnsafeMutableRawPointer.allocate(byteCount: byteCount, alignment: 64) }
    }

    deinit { buffers.forEach { $0.deallocate() } }

    /// The next buffer in turn.
    func take() -> UnsafeMutableRawPointer {
        defer { next = (next + 1) % buffers.count }
        return buffers[next]
    }
}
