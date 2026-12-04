import AmbientKit
import AppKit
import QuartzCore

// The panel over the show (R-997-5: "something i can open and dismiss"; VX-1008), and what a change of
// the config does to the running show: it applies at once and is saved, sparse, a moment later.

extension Host {
    /// Tab or G: the Scenes tab; ⌘, or S: Settings. An open panel comes forward on that tab.
    func openPanel(_ tab: PanelTab) {
        guard isUp, !finished, let director, let window else { return }
        if let panel {
            panel.model.tab = tab
            return panel.makeKeyAndOrderFront(nil)
        }
        let store = thumbnails ?? ThumbnailStore(size: ThumbnailPlan.size(screenWidth: screenFrame.width, screenHeight: screenFrame.height))
        thumbnails = store
        let clipStore = clips ?? ClipStore(journal: journal)
        clips = clipStore
        let model = PanelModel(config: config, defaults: defaults, weather: weather.settings, screen: screenFrame.size,
                               backingScale: window.backingScaleFactor,
                               live: BrowserRules.now(of: director), thumbnails: store, clips: clipStore, tab: tab)
        model.weatherStatus = weather.status
        model.onConfig = { [weak self] config in self?.adopt(config, by: "panel") }
        model.onWeather = { [weak self] choice in self?.weather.adopt(choice) }
        model.onPlay = { [weak self] name in self?.goTo(name, by: "panel") }
        model.onPlayAndClose = { [weak self] name in
            self?.goTo(name, by: "panel")
            self?.panel?.close()
        }
        model.onNext = { [weak self] name in self?.toggleQueue(name, by: "panel") }
        model.onUnqueue = { [weak self] name in self?.dequeue(name, by: "panel") }
        model.onPutBack = { [weak self] name in self?.journal.line("LIFT    \(name) put back (esc)") }
        model.onLift = { [weak self] name in self?.journal.line("LIFT    \(name) lifted") }
        model.onPressKey = { [weak self] code in self?.journal.line("LIFT    key \(code) down during the press") }
        weather.onChange = { [weak model] service in model?.weatherStatus = service.status }
        let pane = Panel(model: model, over: window)
        pane.onClose = { [weak self] in self?.panelClosed() }
        panel = pane
        showCursor() // the panel is used with the pointer; it hides again when the panel goes
        pane.makeKeyAndOrderFront(nil)
        store.resume(order: config.playOrder)
        journal.line("PANEL   opened, \(tab.rawValue)")
    }

    func panelClosed() {
        guard panel != nil else { return }
        panel = nil
        thumbnails?.pause()
        weather.onChange = nil
        saveNow()
        journal.line("PANEL   closed")
        guard !finished else { return }
        window?.makeKeyAndOrderFront(nil)
        if NSApp.isActive { hideCursor() }
    }

    /// The panel's footer and row marks, kept true while the show runs behind (four times a second, and
    /// at once after a move): what is on screen, what comes next, the queue. Written only when it changed.
    func refreshPanel() {
        guard let panel, let director else { return }
        let now = BrowserRules.now(of: director)
        if panel.model.live != now { panel.model.live = now }
    }

    /// The panel's Next: queue the scene, or take it out when it is queued (BrowserRules.nextPress).
    func toggleQueue(_ name: String, by door: String) {
        guard let director else { return }
        switch BrowserRules.nextPress(name, queue: director.queue) {
        case .enqueue: enqueue(name, by: door)
        case .dequeue: dequeue(name, by: door)
        }
    }

    /// A change from the panel or a key: it applies at once — the Director takes the scenes, timing,
    /// order, shuffle and speed, a new frame rate retimes the clock, a new pixel size rebuilds the
    /// picture (LiveChange) — and her file is written a moment later, sparse.
    func adopt(_ new: AmbientConfig, by door: String) {
        guard new != config, !finished, director != nil else { return }
        let change = LiveChange.between(config, new)
        let old = config
        config = new
        let before = (current: director?.currentName, incoming: director?.incomingName)
        if change.rebuildPicture { rebuildPicture() } else { director?.config = new }
        if change.retimeClock {
            startFrameClock()
            journal.line("CLOCK   \(Int(new.fps)) fps")
        }
        if AmbientConfig.clampedSpeed(old.speed) != AmbientConfig.clampedSpeed(new.speed) {
            journal.line("SPEED   \(SpeedSteps.number(new.speed))x (\(door))")
            if isUp { writeState() } // `bin/ambient status` says the speed
        }
        if old.order != new.order { journal.line("ORDER   \(new.order == defaults.order ? "the default" : "hers") (\(door))") }
        if old.shuffle != new.shuffle { journal.line("ORDER   \(new.shuffle ? "shuffled" : "in order") (\(door))") }
        if old.advance != new.advance { journal.line("ROTATE  \(new.advance ? "goes to the next" : "stays until Space") (\(door))") }
        // A scene just turned off — on screen, or dissolving in — is left at once (the Director re-picks).
        if !change.rebuildPicture, let director, director.incomingName != before.incoming {
            journal.line("NEXT    \(before.incoming ?? before.current ?? "?") turned off in settings, dissolving to \(director.incomingName ?? "?")")
        }
        refreshPanel()
        pendingSave?.cancel()
        let save = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.saveNow() } }
        pendingSave = save
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: save)
    }

    /// Her file holds only what differs from the default layer (R-997-9): whatever she left alone keeps
    /// following the default file, even when it changes later.
    func saveNow() {
        guard pendingSave != nil else { return }
        pendingSave?.cancel()
        pendingSave = nil
        do {
            try config.save(to: options.userConfig, over: defaults)
        } catch {
            journal.line("CONFIG  could not save \(options.userConfig.path) (\(error.localizedDescription))")
        }
    }

    /// A new pixel size: a new Director at the new scene size, keeping the scene on screen by name while
    /// it is still on — from a new seed, standing at its place in its year and its hour; one she has just
    /// turned off is not brought back (`Director.rebuilt` decides what survives, pinned) — swapped in with
    /// its first frame in one transaction, so no picture of another season is ever shown. The window
    /// never leaves the screen and no window changes, so nothing behind it shows, focus stays where it
    /// is (FocusRule never hears of it), and the show goes on.
    func rebuildPicture() {
        guard let old = director else { return }
        let size = ShowGeometry.sceneSize(screenWidth: screenFrame.width, screenHeight: screenFrame.height, pixelScale: config.pixelScale)
        let fresh = old.rebuilt(size: size, config: config, seed: UInt64.random(in: 1...UInt64.max))
        director = fresh
        sceneSize = size
        let rest = ShowGeometry.pictureFrame(screenWidth: screenFrame.width, screenHeight: screenFrame.height, pixelScale: config.pixelScale)
        layerOrigin = rest.origin
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        imageLayer.frame = rest
        renderFrame(dt: 0) // the new picture and the orbit's offset, in this same transaction
        CATransaction.commit()
        journal.line("PICTURE \(config.pixelScale.formatted()) points a pixel, \(size.width)x\(size.height), scene=\(fresh.currentName) afresh")
    }
}
