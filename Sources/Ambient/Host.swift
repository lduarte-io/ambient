// The show's host — the app's delegate: the launch and its refusals (one show at a time, InstanceRule;
// the stage, LaunchRule; the icon door's alert, RefusalAlert), coming up (the window at the screen-saver
// level, activation, the hidden cursor, the state file), focus (FocusRule), the pointer, and every exit:
// `wrapUp` stops the clocks, asks a clip's helper to stop (a clip caught at its very last instant may
// still be saved), remembers the scene on screen (LastScene), restores the screen and, when she ended
// the show and no claim stands, hands focus back. The rest of the host is beside it: HostFrames.swift
// (the frame clock, the stage poll, the watchers, each frame), HostMoves.swift (the keys, the Director's
// moves, the command road's requests) and HostPanel.swift (the panel, a change of the config, saving it,
// a new pixel size). The rules are AmbientKit's (Host/), pinned in its tests; README.md is the contract.

import AmbientKit
import AppKit
import QuartzCore

@MainActor
final class Host: NSObject, NSApplicationDelegate {
    let options: Options
    /// The config in force. The panel and the speed keys change it; the Director hears at once.
    var config: AmbientConfig
    /// The default layer alone (no file of hers): what her file is saved over, and the weight a scene
    /// gets when she turns it back on.
    let defaults: AmbientConfig
    let journal: Journal
    lazy var weather = WeatherService(settingsFile: options.weatherFile, memoryFile: options.weatherMemoryFile, journal: journal)
    var panel: Panel?
    /// The Scenes tab's thumbnails, kept for the session once the panel has first opened.
    var thumbnails: ThumbnailStore?
    /// The Clips tab's choices and the clip being written, kept for the session once the panel has first
    /// opened — so closing the panel lets a clip finish.
    var clips: ClipStore?
    var pendingSave: DispatchWorkItem?
    var window: AmbientWindow?
    let imageLayer = CALayer()
    var director: Director?
    var sceneSize = PixelSize(width: 1, height: 1)
    /// The show's screen, in points: the scene's size is worked out from it at each pixel size.
    var screenFrame = CGRect.zero
    var timers: [Timer] = []
    /// The frame clock, one of `timers`; retimed when she changes the frame rate.
    var frameTimer: Timer?
    var signals: [DispatchSourceSignal] = []
    let launched = CACurrentMediaTime()
    var lastFrame = CACurrentMediaTime()
    var startedAt = Date()
    var previousApp: NSRunningApplication?
    var cursorHidden = false
    var becameActive = false
    var isUp = false
    var launchVerdict: StageVerdict?
    var stageWatch = StageWatch()
    var paused: Set<String> = []
    var shownScene = ""
    /// How the first scene was chosen, for the ON line: "last" (where she left off), "asked" (--scene)
    /// or "order" (the first of the play order that is on).
    var openedOn = "order"
    var finished = false
    var layerOrigin = CGPoint.zero
    var hiddenOn = CGMainDisplayID()
    /// The buffers the layer's images point into (FrameBuffers), sized to the scene; a new pixel size
    /// brings a new set.
    var frameBuffers: FrameBuffers?
    let frameColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    /// Whether this launch shows the first-open line (FirstOpen, decided in main before anything was
    /// written), and its layer while it is up (HostFirstOpen.swift).
    let firstOpenLine: Bool
    var firstOpenLayer: CALayer?

    init(options: Options, config: AmbientConfig, defaults: AmbientConfig, journal: Journal, firstOpenLine: Bool) {
        self.options = options
        self.config = config
        self.defaults = defaults
        self.journal = journal
        self.firstOpenLine = firstOpenLine
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        let me = NSRunningApplication.current
        // Another show already up: the bundle id lists the clip helper inside the bundle too, so only a
        // process whose executable is the app's own counts (InstanceRule; ladder round 1, n8).
        if let id = me.bundleIdentifier {
            let listed = NSRunningApplication.runningApplications(withBundleIdentifier: id)
                .map { InstanceRule.Listed(pid: $0.processIdentifier, executable: $0.executableURL?.lastPathComponent) }
            if InstanceRule.anotherShowIsRunning(listed, ownPID: me.processIdentifier,
                                                 appExecutable: me.executableURL?.lastPathComponent ?? "Ambient") {
                return refuse("already running", code: 5)
            }
        }
        guard let screen = builtInScreen() else { return refuse("no screen", code: 6) }
        let verdict = StageClaim.read(lockDirectory: options.stageDir, allowedClaimant: options.allowClaimant)
        let locked = (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
        if let no = LaunchRule.refusal(stage: verdict, screenLocked: locked,
                                       displayAsleep: CGDisplayIsAsleep(displayID(screen)) != 0) {
            return refuse(no.reason, code: no.exitCode, stage: verdict)
        }

        if let pid = options.returnPID, pid != me.processIdentifier, let app = NSRunningApplication(processIdentifier: pid) {
            previousApp = app
        } else if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != me.processIdentifier {
            previousApp = front
        }

        let frame = screen.frame
        screenFrame = frame
        sceneSize = ShowGeometry.sceneSize(screenWidth: frame.width, screenHeight: frame.height, pixelScale: config.pixelScale)
        // Where she left off (R-1035-6), unless --scene names a scene or that one is gone or off.
        let start = LastScene.opening(asked: options.scene, remembered: LastScene.read(at: options.lastSceneFile), config: config)
        openedOn = start == nil ? "order" : start == options.scene ? "asked" : "last"
        let director = Director(size: sceneSize, config: config,
                                seed: options.seed ?? UInt64.random(in: 1...UInt64.max),
                                start: start, stay: options.stay)
        self.director = director

        let w = AmbientWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false, screen: screen)
        // Screen-saver level (1000) puts the show above everything drawn the ordinary way: the Dock (20),
        // the menu bar (24), and Notification Center, which draws its banners and alerts in one
        // full-screen window at layer 21 (read from CGWindowListCopyWindowInfo on macOS 27.0.1). So a
        // banner that arrives during the show is drawn beneath it and waits in Notification Center
        // (R-997-8). Above it are only the cursor, the accessibility overlays and the input-source
        // switcher. The collection behaviour below has no part in this; it only keeps the show on
        // every Space and out of the window cycle.
        w.level = .screenSaver
        w.backgroundColor = .black
        w.isOpaque = true
        w.hasShadow = false
        w.isReleasedWhenClosed = false
        w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        w.animationBehavior = .none
        let view = AmbientView(frame: NSRect(origin: .zero, size: frame.size))
        view.wantsLayer = true
        view.layer?.backgroundColor = CGColor(gray: 0, alpha: 1)
        view.onKey = { [weak self] key in self?.keyPressed(key) }
        view.onPointer = { [weak self] point, clicked in self?.pointer(at: point, clicked: clicked) }
        view.onPointerExit = { [weak self] in self?.pointerExited() }
        imageLayer.magnificationFilter = .nearest
        imageLayer.minificationFilter = .nearest
        imageLayer.contentsGravity = .resize
        imageLayer.actions = ["contents": NSNull(), "position": NSNull(), "bounds": NSNull()]
        imageLayer.frame = ShowGeometry.pictureFrame(screenWidth: frame.width, screenHeight: frame.height, pixelScale: config.pixelScale)
        layerOrigin = imageLayer.frame.origin
        view.layer?.addSublayer(imageLayer)
        w.contentView = view
        window = w
        hiddenOn = displayID(screen)

        renderFrame(dt: 0)
        w.makeKeyAndOrderFront(nil)
        w.makeFirstResponder(view)
        guard w.isVisible else { return refuse("the window did not come up", code: 8) }
        launchVerdict = verdict
        installWatchers()
        startFrameClock()
        if options.activate {
            // Activation is a request the system may decline. The show is up only once it is active
            // (that is what lets it hide the cursor and hear Esc and Space):
            // applicationDidBecomeActive declares it; if that never comes, it refuses.
            //
            // VX-531 (notes/vx-531-activation.md): under macOS 14+ cooperative activation the request
            // is granted when the launch was the user's (the icon) or the active app yielded to us.
            // The command road's `open` from a terminal that is in front is attributed to it and
            // works; from a background shell (ssh, a detached tmux) nothing active stands behind the
            // request and nothing yields, so it can be declined. The deprecated ignoring-other-apps
            // form is kept because it is the one measured to work on the coordinator's road
            // (README); `NSApp.activate()` alone was measured not to.
            NSApp.activate(ignoringOtherApps: true)
            if NSApp.isActive { declareUp() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self, !self.isUp, !self.finished else { return }
                // Say what the system saw, so a decline can be traced from the log alone, then ask
                // once more the cooperative way, naming the app in front — the call that returns the
                // system's verdict — and refuse a beat later if that did not bring it up either.
                let front = NSWorkspace.shared.frontmostApplication
                let allowed = front.map { NSRunningApplication.current.activate(from: $0, options: []) } ?? false
                self.journal.line("DECLINE front=\(front?.localizedName ?? "none") front-pid=\(front?.processIdentifier ?? 0) door=\(self.options.door) policy=\(NSApp.activationPolicy() == .regular ? "regular" : "accessory") key-window=\(self.window?.isKeyWindow == true) return-pid=\(self.options.returnPID.map(String.init) ?? "none") retry-allowed=\(allowed)")
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    guard let self, !self.isUp, !self.finished else { return }
                    self.refuse("activation was declined (the cursor could not be hidden)", code: 9)
                }
            }
        } else {
            declareUp()
        }
    }

    /// The moment the ambient is really up: visible, active, cursor hidden. Only now does the state file
    /// appear, and `on` waits for it before it says ON.
    func declareUp() {
        guard !isUp, !finished, let director, window?.isVisible == true else { return }
        hideCursor()
        // A request left from before this show came up was not meant for it.
        if AskFile.discard(at: options.askFile) { journal.line("ASK     one left from before the show, dropped") }
        isUp = true
        startedAt = Date()
        journal.line("ON      pid=\(NSRunningApplication.current.processIdentifier) scene=\(director.currentName) opened=\(openedOn) size=\(sceneSize.width)x\(sceneSize.height) fps=\(Int(config.fps)) door=\(options.door) stage=\(launchVerdict?.summary ?? "?") return-to=\(previousApp?.localizedName ?? "none") bundle=\(Bundle.main.bundlePath)")
        writeState()
        weather.tick()
        if firstOpenLine { showFirstOpenLine() }
    }

    func showCursor() {
        guard cursorHidden else { return }
        CGDisplayShowCursor(hiddenOn)
        cursorHidden = false
    }

    func hideCursor() {
        guard !cursorHidden else { return }
        CGDisplayHideCursor(hiddenOn)
        cursorHidden = true
    }

    func applicationDidBecomeActive(_ note: Notification) {
        becameActive = true
        guard window != nil else { return }
        declareUp()
        // Back from a flicker: the cursor stays hidden unless the panel is open.
        if isUp, panel == nil { hideCursor() }
    }

    /// The icon clicked again while the show is up: nothing to open.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { false }

    /// Another app may have taken the keyboard. The show covers the screen, so staying up would hide
    /// whatever she is now typing into: if, a beat later, the app is still inactive and another app is
    /// in front, it goes and leaves focus where it went (FocusRule). Its own panel is one of its own
    /// windows: moving between the panel and the show never resigns the app, and a moment's flicker
    /// that ends with Ambient active again changes nothing. (Opening or closing the panel and a new pixel
    /// size never come here at all: the panel is this app's own, and a new pixel size changes only the
    /// picture's layer, no window. A resign that did not end the show is logged, so a live look can
    /// tell.)
    func applicationDidResignActive(_ note: Notification) {
        guard becameActive, !finished else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + FocusRule.settleSeconds) { [weak self] in
            guard let self, !self.finished else { return }
            let front = NSWorkspace.shared.frontmostApplication
            guard FocusRule.lostFocusEndsShow(stillActive: NSApp.isActive, frontPID: front?.processIdentifier,
                                              ownPID: NSRunningApplication.current.processIdentifier) else {
                self.journal.line("FOCUS   resigned and stayed (active=\(NSApp.isActive) front=\(front?.localizedName ?? "none") panel=\(self.panel != nil))")
                return
            }
            self.finish("lost focus to \(front?.localizedName ?? "another app")", cause: .lostFocus)
        }
    }

    /// A quit Apple Event (osascript, a logout or restart) tidies up like every other exit and then lets
    /// the termination proceed. Never .terminateCancel: that would abort a logout or restart.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        wrapUp("quit request")
        return .terminateNow
    }

    // MARK: The pointer (it never ends the show; the scene plays with it)

    func pointer(at point: CGPoint, clicked: Bool) {
        guard isUp, !finished, let director else { return }
        // Where the picture sits right now, burn-in orbit included.
        let origin = imageLayer.frame.origin
        guard let p = PointerMap.scenePoint(viewX: point.x, viewY: point.y, layerOriginX: origin.x, layerOriginY: origin.y,
                                            pixelScale: config.pixelScale, size: sceneSize) else { return pointerExited() }
        director.pointerMoved(x: p.x, y: p.y)
        if clicked { director.pointerClicked(x: p.x, y: p.y) }
    }

    /// Out of the picture. (A pointer that just stops is the Director's to notice, after four seconds.)
    func pointerExited() {
        director?.pointerLeft()
    }

    func writeState() {
        journal.writeState(pid: NSRunningApplication.current.processIdentifier,
                           scene: shownScene.isEmpty ? director?.currentName ?? "?" : shownScene,
                           since: startedAt, window: window?.windowNumber ?? 0, speed: director?.speed ?? 1)
    }

    // MARK: Exits

    func refuse(_ why: String, code: Int32, stage: StageVerdict? = nil) {
        finished = true
        // VX-1001: while this process is still here — above all while the icon door's alert waits for
        // her OK — `bin/ambient` must not take it for the show. Not for "already running": that one goes
        // at once, and the instance already up may be another refusal's alert, whose mark it would take.
        if code != 5 { journal.markRefusing() }
        timers.forEach { $0.invalidate() }
        restoreScreen(handBackFocus: options.door == .command)
        journal.clearState()
        journal.line("REFUSED \(why)")
        FileHandle.standardError.write(Data("Ambient: refused — \(why)\n".utf8))
        // The icon door has no terminal to read: it says why in one alert that comes to the front, takes
        // the keyboard (Return or Esc) and goes by itself after about twenty seconds (RefusalAlert,
        // RefusalPanel; the live look's V1-3), then the process goes. The command road shows nothing and
        // takes no focus. (A second click on the icon while the show is up never gets here; "already
        // running" needs no words.)
        if RefusalAlert.shows(door: options.door, code: code) {
            let words = RefusalAlert.words(stage: stage, reason: why)
            return RefusalPanel.present(title: words.title, text: words.text) { [self] how in
                journal.line("ALERT   \(how.rawValue)")
                leave(code)
            }
        }
        leave(code)
    }

    /// A refusal's last beat: its mark cleared (VX-1001), then the exit with its code.
    private func leave(_ code: Int32) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [self] in
            MainActor.assumeIsolated { if code != 5 { journal.clearRefusing() } }
            exit(code)
        }
    }

    /// Cursor back, window away, and (unless someone else just took it) activation handed back to the app
    /// that was frontmost when `on` ran.
    func restoreScreen(handBackFocus: Bool) {
        showCursor()
        panel?.orderOut(nil)
        window?.orderOut(nil)
        if handBackFocus, let prev = previousApp, !prev.isTerminated, NSApp.isActive {
            NSApp.yieldActivation(to: prev)
            prev.activate(from: .current, options: [])
        }
    }

    /// Everything an exit does before the process goes, once: stop drawing, restore the screen and
    /// (when she ended it and no claim stands, FocusRule.handsFocusBack) focus, clear the state file, and
    /// log why. The stage is read here, at the exit: the stage hook's TERM looks like `off`.
    func wrapUp(_ why: String, cause: ShowExit = .asked) {
        guard !finished else { return }
        let stage = StageClaim.read(lockDirectory: options.stageDir, allowedClaimant: options.allowClaimant)
        let restoreFocus = FocusRule.handsFocusBack(after: cause, stage: stage)
        finished = true
        timers.forEach { $0.invalidate() }
        signals.forEach { $0.cancel() }
        // A clip's helper is asked to stop; a clip caught at its very last instant may still be saved.
        clips?.showEnded()
        saveNow()
        // A clean end of a show that was up: the next launch opens where she left off (R-1035-6).
        if isUp, let director {
            do { try LastScene.remember(director.currentName, at: options.lastSceneFile) } catch {
                journal.line("CONFIG  could not save \(options.lastSceneFile.path) (\(error.localizedDescription))")
            }
        }
        weather.stop()
        restoreScreen(handBackFocus: restoreFocus)
        journal.clearState()
        let up = CACurrentMediaTime() - launched
        journal.line(String(format: "OFF     %@ (up %.1f s, return-to=%@)", why, up,
                            restoreFocus ? (previousApp?.localizedName ?? "none")
                                : stage.permitsAmbient ? "-" : "- (stage \(stage.summary))"))
    }

    /// The exit for everything but a quit request: wrap up, then go after a beat for the activation
    /// hand-back to land.
    func finish(_ why: String, cause: ShowExit = .asked) {
        guard !finished else { return }
        wrapUp(why, cause: cause)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { exit(0) }
    }
}
