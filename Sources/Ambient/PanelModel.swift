import AmbientKit
import AppKit
import SwiftUI

// The panel's model: the config as the panel edits it, what is true about the show right now, and the
// doors back to the host. Every rule it applies is AmbientKit's (BrowserRules, PaneRules, LiveSettings,
// WeatherRule); this file only binds them to the face. The host hears every change at once (`onConfig`)
// and carries out the Director's moves (`onPlay`, `onNext`, …), logging them.

enum PanelTab: String, CaseIterable, Identifiable {
    case scenes, settings, clips
    var id: String { rawValue }
    var title: String {
        switch self {
        case .scenes: "Scenes"
        case .settings: "Settings"
        case .clips: "Clips"
        }
    }
}

@MainActor
final class PanelModel: ObservableObject {
    @Published var config: AmbientConfig {
        didSet {
            guard config != oldValue else { return }
            if let m = BrowserRules.minutesToRemember(config) { lastMinutes = m }
            onConfig(config)
        }
    }
    @Published var weather: WeatherSettings {
        didSet { if weather != oldValue { onWeather(weather) } }
    }
    @Published var weatherStatus = ""
    /// Leaving the Scenes tab closes an open row menu, so the next Esc closes the panel, not a menu no one
    /// can see (ladder round 1, m2). The list's frame is kept as last measured: off the Scenes tab
    /// `BrowserRules.panelClick` swallows every right-click whatever the frame says, the panel's layout is
    /// fixed, and back on the Scenes tab the handle and a row's right-click work at once, without waiting
    /// for the list to report its frame again (ladder round 2, R2-1).
    @Published var tab: PanelTab {
        didSet {
            guard tab != oldValue, tab != .scenes else { return }
            menuRow = nil
        }
    }
    /// The group chip: nil = All. (A row's menu belongs to the list it was opened in.)
    @Published var filter: SceneGroup? { didSet { if filter != oldValue { menuRow = nil } } }
    /// What is true about the show now (the footer and the row marks), kept live by the host.
    @Published var live: BrowserRules.ShowNow

    /// The default layer alone: what each "Default" button and "Reset order" go back to. Her file holds
    /// only what differs from it, so a value at its default keeps following the default file.
    let defaults: AmbientConfig
    /// The weight each scene comes back with when it is turned on again (the default config's).
    let onWeights: [String: Double]
    /// The show's screen, in points: the picture's size at each pixel size.
    let screen: CGSize
    let thumbnails: ThumbnailStore
    /// The clip being saved and the Clips tab's choices: the Host's, so they outlive the panel.
    let clips: ClipStore
    /// The usual minutes before she chose "stay until Space", for "go to the next" to bring back.
    private(set) var lastMinutes: Double?

    // Re-ordering by hand (V1-1; PanelReorder.swift): never the system drag.
    /// Every row's pitch (ThumbnailPlan.rowHeight), so where a lifted row lands is arithmetic.
    let rowHeight: Double
    /// The handle's press and the row it has lifted, while one is (HandlePress: Esc holds the rest of
    /// the press, VX-1042).
    @Published var press = HandlePress()
    /// The row lifted by its handle, while one is.
    var lift: RowLift? { press.lift }
    /// The row ⌥↑ and ⌥↓ move: the last one she clicked, lifted or moved.
    @Published var selected: String?
    /// The row whose menu is open.
    @Published var menuRow: String?
    /// Where the list is scrolled to: a lift near an edge and a moved row scroll it.
    @Published var scrollPosition = ScrollPosition(edge: .top)
    /// The row whose caption a click has unfolded, and how much taller it is drawn (CaptionFold; her S2-6).
    /// Never saved: it lasts as long as the panel.
    @Published var captions = CaptionFold()
    /// The list's scroll as it last was, and its frame in the panel (top-left, as the pointer is read).
    var scroll = ListScroll()
    var listFrame = CGRect.zero
    /// The pointer during a lift (the same coordinates), for the scrolling near the edges.
    var liftPointerY = 0.0
    var autoScrollTimer: Timer?

    var onConfig: (AmbientConfig) -> Void = { _ in }
    var onWeather: (WeatherSettings) -> Void = { _ in }
    var onPlay: (String) -> Void = { _ in }
    var onPlayAndClose: (String) -> Void = { _ in }
    var onNext: (String) -> Void = { _ in }
    var onUnqueue: (String) -> Void = { _ in }
    /// Esc put a lifted row back (the host logs it, so a live look can see the Esc arrived).
    var onPutBack: (String) -> Void = { _ in }
    /// A row lifted by its handle, and a key-down (its code) during a press that has lifted: the host logs
    /// both, so a live look can tell what the press heard (VX-1042).
    var onLift: (String) -> Void = { _ in }
    var onPressKey: (UInt16) -> Void = { _ in }

    init(config: AmbientConfig, defaults: AmbientConfig, weather: WeatherSettings, screen: CGSize, backingScale: Double,
         live: BrowserRules.ShowNow, thumbnails: ThumbnailStore, clips: ClipStore, tab: PanelTab) {
        self.config = config
        self.defaults = defaults
        self.weather = weather
        self.screen = screen
        self.live = live
        self.thumbnails = thumbnails
        self.clips = clips
        self.tab = tab
        self.rowHeight = ThumbnailPlan.rowHeight(thumbnails.size, backingScale: backingScale)
        self.onWeights = Dictionary(defaults.roster.map { ($0.name, $0.weight) }, uniquingKeysWith: { a, _ in a })
        self.lastMinutes = BrowserRules.minutesToRemember(config)
    }

    // MARK: The Scenes tab

    /// The rows under the chosen chip, in the play order.
    var rows: [String] { BrowserRules.rows(config, group: filter) }
    var canReorder: Bool { BrowserRules.canReorder(group: filter) }
    var hasOwnOrder: Bool { BrowserRules.hasOwnOrder(config, defaults: defaults) }

    func resetOrder() { withAnimation(.easeOut(duration: 0.2)) { config = BrowserRules.resetOrder(config, defaults: defaults) } }

    func isOn(_ name: String) -> Binding<Bool> {
        Binding(get: { self.config.isOn(name) },
                set: { self.config.setOn(name, $0, onWeight: self.onWeights[name] ?? 1) })
    }

    /// The last scene left on cannot be turned off: the show always has something to show.
    func isLastOn(_ name: String) -> Bool { config.isOn(name) && !config.canTurnOff(name) }

    func minutes(_ name: String) -> Binding<Double?> {
        Binding(get: { self.config.scenes.first { $0.name == name }?.minutes },
                set: { self.config.setMinutes(name, $0) })
    }

    func queuePlace(_ name: String) -> Int? { BrowserRules.queuePlace(name, queue: live.queue) }

    /// The list as it is drawn: every row one pitch tall, the open caption's row taller (ListPitch).
    var pitch: ListPitch {
        ListPitch(rowHeight: rowHeight, open: captions.open.flatMap { rows.firstIndex(of: $0) }, extra: captions.extra)
    }

    /// A click on a row's caption (CaptionClick): it unfolds or folds, and nothing else happens.
    func captionClicked(_ name: String) { captions.clicked(name) }

    /// A row's height as drawn; only the open caption's row counts, and an unchanged one changes nothing.
    func captionMeasured(_ name: String, height: Double) {
        var c = captions
        c.measured(name, height: height, pitch: rowHeight)
        if c != captions { captions = c }
    }

    /// "When a scene's minutes are up": go to the next (true) or stay until Space.
    var movesOn: Binding<Bool> {
        Binding(get: { BrowserRules.movesOn(self.config) },
                set: { self.config = BrowserRules.setMovesOn($0, self.config, defaults: self.defaults, last: self.lastMinutes) })
    }

    /// "Order": shuffled (true) or in this order.
    var shuffled: Binding<Bool> {
        Binding(get: { self.config.shuffle }, set: { self.config = BrowserRules.setShuffled($0, self.config) })
    }

    // MARK: The Settings tab

    var defaultMinutes: Binding<Double> {
        Binding(get: { self.config.rotateMinutes },
                set: { self.config.rotateMinutes = min(max(0, $0.isFinite ? $0 : 0), AmbientConfig.longestMinutes) })
    }

    var dissolveSeconds: Binding<Double> {
        Binding(get: { self.config.dissolveSeconds },
                set: { self.config.dissolveSeconds = min(max(0, $0.isFinite ? $0 : 0), 30) })
    }

    // The picture (R-997-9): both apply at once — the frame clock is retimed, or the picture rebuilt at
    // the new size — and neither is written to her file while it is the default.

    var frameRate: Binding<Double> {
        Binding(get: { self.config.fps }, set: { self.config.setFrameRate($0) })
    }

    var pixelScale: Binding<Double> {
        Binding(get: { self.config.pixelScale }, set: { self.config.setPixelScale($0) })
    }

    var frameRateIsDefault: Bool { config.fps == defaults.fps }
    var pixelScaleIsDefault: Bool { config.pixelScale == defaults.pixelScale }
    func useDefaultFrameRate() { config.fps = defaults.fps }
    func useDefaultPixelScale() { config.pixelScale = defaults.pixelScale }

    /// The picture's size in scene pixels at this pixel size: "576 × 373".
    func sceneSizeText(pixelScale: Double) -> String {
        ShowGeometry.text(ShowGeometry.sceneSize(screenWidth: screen.width, screenHeight: screen.height, pixelScale: pixelScale))
    }

    /// The speed, on the steps the keys walk (½× … 32×). A speed off the steps (a hand-edited config)
    /// shows no step chosen until she picks one.
    var speed: Binding<Double> {
        Binding(get: { AmbientConfig.clampedSpeed(self.config.speed) },
                set: { self.config.speed = AmbientConfig.clampedSpeed($0) })
    }

    var speedIsNormal: Bool { AmbientConfig.clampedSpeed(config.speed) == 1 }
    func useNormalSpeed() { config.speed = 1 }

    // MARK: The Clips tab

    /// The picture the show draws now — this screen at the pixel size in force — which a clip is made of,
    /// so a clip looks exactly like the show.
    var clipPicture: PixelSize {
        ShowGeometry.sceneSize(screenWidth: screen.width, screenHeight: screen.height, pixelScale: config.pixelScale)
    }

    /// The scene a clip would be of now: hers, or the one on screen.
    var clipScene: String { clips.choices.sceneName(onScreen: live.now) }

    /// The movie the choices would make now.
    var clipPlan: ClipPlan { clips.choices.plan(sceneSize: clipPicture, showSpeed: config.speed) }

    /// Save clip: the helper starts on the plan as it stands; the show is not touched.
    func saveClip() { clips.start(scene: clipScene, plan: clipPlan) }
}
