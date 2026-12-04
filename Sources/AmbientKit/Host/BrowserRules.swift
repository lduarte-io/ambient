import Foundation

// What the panel's Scenes tab may do to the config and the Director (notes/vx-1035-plan.md §4.1, VX-1008:
// "i need to be able to click on which scene i want … i shoudl be able to choose whether i want to
// progress as well … i can't even see all the scenes easily"), as pure rules: which rows a group chip
// shows, what a drag does to her order, Reset order, Play and Next, the two choices (whether the show
// moves on by itself; in order or shuffled), what the footer says, and how a row is moved by hand.
// The SwiftUI files are only the face; the host carries out the Director's moves and logs them.

public enum BrowserRules {
    // MARK: Rows

    /// The rows the Scenes tab lists: every registered scene in the play order, or only one group's
    /// (the group chips; nil = All). A scene that is off keeps its row and its place.
    public static func rows(_ config: AmbientConfig, group: SceneGroup?) -> [String] {
        rows(config, group: group, in: .registered)
    }

    static func rows(_ config: AmbientConfig, group: SceneGroup?, in catalog: SceneCatalog) -> [String] {
        let order = config.playOrder(in: catalog)
        guard let group else { return order }
        return order.filter { catalog.type(named: $0)?.group == group }
    }

    /// Dragging is offered only under All: a filtered list cannot say where a row lands among the
    /// rows it hides.
    public static func canReorder(group: SceneGroup?) -> Bool { group == nil }

    // MARK: Her order

    /// A drag under All: the rows at `offsets` land before the row at `destination` (SwiftUI's
    /// `onMove` convention: `destination` counts the rows as they stood before the move). Her order
    /// becomes the whole list as it now stands; one that has come back to the default order is the
    /// default's own list again, so her file stays sparse.
    public static func move(_ config: AmbientConfig, fromOffsets offsets: IndexSet, toOffset destination: Int,
                            defaults: AmbientConfig) -> AmbientConfig {
        move(config, fromOffsets: offsets, toOffset: destination, defaults: defaults, in: .registered)
    }

    static func move(_ config: AmbientConfig, fromOffsets offsets: IndexSet, toOffset destination: Int,
                     defaults: AmbientConfig, in catalog: SceneCatalog) -> AmbientConfig {
        var names = config.playOrder(in: catalog)
        let moving = offsets.filter { $0 >= 0 && $0 < names.count }
        guard !moving.isEmpty else { return config }
        let to = min(max(0, destination), names.count)
        let picked = moving.map { names[$0] }
        let landing = to - moving.filter { $0 < to }.count
        for i in moving.sorted(by: >) { names.remove(at: i) }
        names.insert(contentsOf: picked, at: landing)
        var c = config
        c.order = names == defaults.playOrder(in: catalog) ? defaults.order : names
        return c
    }

    /// "Reset order": back to the default, grouped. Her file no longer names an order.
    public static func resetOrder(_ config: AmbientConfig, defaults: AmbientConfig) -> AmbientConfig {
        var c = config
        c.order = defaults.order
        return c
    }

    /// Whether there is an order of hers to reset (the button is greyed otherwise).
    public static func hasOwnOrder(_ config: AmbientConfig, defaults: AmbientConfig) -> Bool {
        config.order != defaults.order
    }

    // MARK: Re-ordering by hand (the live look's V1-1)
    //
    // Never the system drag: its image is drawn in a window at layer 500, beneath the show and the panel,
    // so nothing was seen moving and the drop did nothing. A row is lifted by its handle inside the panel
    // (RowLift), or moved by its menu or by ⌥↑ ⌥↓ — every road through `moveRow`, so a drop saves her
    // order exactly as a drop always did.

    /// The row at `from` now stands at `to` (both counted in the list as it stands under All; `to` is
    /// where the row lands, as `landingIndex` and `target` give it). Through `move`, so her order is the
    /// whole list as it now stands, or the default's own list again when it has come back to it.
    public static func moveRow(_ config: AmbientConfig, from: Int, to: Int, defaults: AmbientConfig) -> AmbientConfig {
        moveRow(config, from: from, to: to, defaults: defaults, in: .registered)
    }

    static func moveRow(_ config: AmbientConfig, from: Int, to: Int, defaults: AmbientConfig,
                        in catalog: SceneCatalog) -> AmbientConfig {
        guard from != to else { return config }
        return move(config, fromOffsets: [from], toOffset: to > from ? to + 1 : to, defaults: defaults, in: catalog)
    }

    /// Where a lifted row lands: from the row it was lifted from, how far it has travelled since
    /// (points, down positive — the pointer's travel and the list's scrolling under it), the row pitch
    /// and the number of rows. Half a row's travel moves it one place; it never leaves the list.
    public static func landingIndex(from start: Int, travel: Double, rowHeight: Double, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let s = min(max(0, start), count - 1)
        guard travel.isFinite, rowHeight.isFinite, rowHeight > 0 else { return s }
        let places = (travel / rowHeight).rounded(.toNearestOrAwayFromZero)
        return s + Int(min(max(places, Double(-s)), Double(count - 1 - s)))
    }

    /// While a row is lifted, how each other row stands aside to open the gap where it would land, in
    /// rows: −1 (up one), +1 (down one) or 0.
    public static func gapShift(row: Int, lifted: Int, landing: Int) -> Int {
        if row == lifted { return 0 }
        if lifted < landing, row > lifted, row <= landing { return -1 }
        if landing < lifted, row >= landing, row < lifted { return 1 }
        return 0
    }

    /// The row menu's four moves, and ⌥↑ ⌥↓.
    public enum RowMove: CaseIterable, Equatable, Sendable {
        case toTop, up, down, toBottom

        public var title: String {
            switch self {
            case .toTop: "Move to top"
            case .up: "Move up"
            case .down: "Move down"
            case .toBottom: "Move to bottom"
            }
        }
    }

    /// Where the move takes the row at `index` of `count`, or nil where it cannot apply (the row is
    /// already there): the menu greys that item, and the key does nothing.
    public static func target(_ move: RowMove, index: Int, count: Int) -> Int? {
        guard count > 1, index >= 0, index < count else { return nil }
        switch move {
        case .toTop: return index > 0 ? 0 : nil
        case .up: return index > 0 ? index - 1 : nil
        case .down: return index < count - 1 ? index + 1 : nil
        case .toBottom: return index < count - 1 ? count - 1 : nil
        }
    }

    /// The menu's move (or ⌥↑ ⌥↓) on the named row, under All.
    public static func moveRow(_ config: AmbientConfig, named name: String, _ move: RowMove, defaults: AmbientConfig) -> AmbientConfig {
        moveRow(config, named: name, move, defaults: defaults, in: .registered)
    }

    static func moveRow(_ config: AmbientConfig, named name: String, _ move: RowMove, defaults: AmbientConfig,
                        in catalog: SceneCatalog) -> AmbientConfig {
        let rows = config.playOrder(in: catalog)
        guard let i = rows.firstIndex(of: name), let to = target(move, index: i, count: rows.count) else { return config }
        return moveRow(config, from: i, to: to, defaults: defaults, in: catalog)
    }

    /// What a key-down in the panel means before `KeyRule.pane` hears it. While a row is lifted, Esc puts
    /// it back and every other key waits (no tab change, no close, mid-press); while a row's menu is
    /// open, Esc closes the menu, not the panel; ⌥↑ and ⌥↓ move the selected row (held, they repeat) —
    /// unless she is typing in a field, where they are the field's. Anything else is `KeyRule.pane`'s.
    public enum PanelKeyAct: Equatable, Sendable { case cancelLift, swallow, closeMenu, moveRow(RowMove), pass }

    public static func panelKey(_ key: KeyPress, lifting: Bool, menuOpen: Bool, rowSelected: Bool, typing: Bool) -> PanelKeyAct {
        if lifting { return key.keyCode == KeyRule.escape && !key.isRepeat ? .cancelLift : .swallow }
        if menuOpen, key.keyCode == KeyRule.escape { return key.isRepeat ? .swallow : .closeMenu }
        if key.option, !key.command, !key.control, rowSelected, !typing {
            switch key.keyCode {
            case KeyRule.upArrow: return .moveRow(.up)
            case KeyRule.downArrow: return .moveRow(.down)
            default: break
            }
        }
        return .pass
    }

    /// While a row is lifted near the list's top or bottom edge, the list scrolls: points a tick
    /// (negative = up), faster the nearer the pointer is to the edge or the further past it, nothing away
    /// from the edges. `top` and `bottom` are the list's edges in the pointer's coordinates (y down).
    public static let autoScrollEdge = 36.0
    public static let autoScrollFastest = 14.0

    public static func autoScroll(pointerY: Double, top: Double, bottom: Double) -> Double {
        guard pointerY.isFinite, top.isFinite, bottom.isFinite, bottom > top else { return 0 }
        let zone = min(autoScrollEdge, (bottom - top) / 3)
        if pointerY < top + zone { return -autoScrollFastest * min(1, (top + zone - pointerY) / zone) }
        if pointerY > bottom - zone { return autoScrollFastest * min(1, (pointerY - (bottom - zone)) / zone) }
        return 0
    }

    /// A scroll offset the list can take: from 0 to where its last row meets the bottom.
    public static func clampedScroll(_ y: Double, content: Double, viewport: Double) -> Double {
        let most = max(0, (content.isFinite ? content : 0) - (viewport.isFinite ? viewport : 0))
        return y.isFinite ? min(max(0, y), most) : 0
    }

    /// The scroll that brings the row at `index` wholly into view, or nil when it already is, in the list
    /// read at its pitch alone (no caption open): the form the pins in `BrowserRuleTests` read. The app
    /// reads the list as drawn (the form below).
    static func scrollToShow(row index: Int, rowHeight: Double, scroll: Double, viewport: Double, content: Double) -> Double? {
        scrollToShow(row: index, pitch: ListPitch(rowHeight: rowHeight), scroll: scroll, viewport: viewport, content: content)
    }

    /// The same, in the list as it is drawn (an open caption's row taller: `ListPitch`): a row moved by the
    /// menu or the keys stays where she can see it.
    public static func scrollToShow(row index: Int, pitch: ListPitch, scroll: Double, viewport: Double, content: Double) -> Double? {
        guard index >= 0, pitch.rowHeight > 0, viewport > 0 else { return nil }
        let top = pitch.top(ofRow: index), bottom = top + pitch.height(ofRow: index)
        let want: Double
        if top < scroll { want = top } else if bottom > scroll + viewport { want = bottom - viewport } else { return nil }
        let y = clampedScroll(want, content: content, viewport: viewport)
        return y == scroll ? nil : y
    }

    /// The row under a point `y` points below the list's top edge, the list scrolled `scroll` points, nil
    /// past the last row, in the list read at its pitch alone (no caption open): the form the pins in
    /// `BrowserRuleTests` read. A right-click's row is read in the list as drawn (`ListPitch.row`, through
    /// `panelClick`'s pitch form).
    static func rowIndex(atY y: Double, scroll: Double, rowHeight: Double, count: Int) -> Int? {
        ListPitch(rowHeight: rowHeight).row(atY: y, scroll: scroll, count: count)
    }

    /// What a mouse-down in the panel is, before AppKit hears it (ladder round 1, m2). The left button's
    /// is the panel's own. The right button's opens a row's menu — drawn inside the panel — only on a row
    /// of the Scenes tab under All; everywhere else it is swallowed: off the rows, under a group chip, on
    /// the Settings or Clips tab (where the list's frame of a moment ago means nothing), so AppKit never
    /// opens a system context menu there (a text field's Cut, Copy and Paste), which would open at layer
    /// 101, beneath the show. `point` and `listFrame` are in the panel's top-left coordinates.
    public enum PanelClick: Equatable, Sendable { case pass, openRowMenu(Int), swallow }

    /// A mouse-down in the list read at its pitch alone (no caption open): the form the pins in
    /// `BrowserRuleTests` read. The app reads the list as drawn (the form below).
    static func panelClick(rightButton: Bool, at point: CGPoint, onScenesTab: Bool, group: SceneGroup?,
                           listFrame: CGRect, scroll: Double, rowHeight: Double, count: Int) -> PanelClick {
        panelClick(rightButton: rightButton, at: point, onScenesTab: onScenesTab, group: group, listFrame: listFrame,
                   scroll: scroll, pitch: ListPitch(rowHeight: rowHeight), count: count)
    }

    /// The same, in the list as it is drawn (an open caption's row taller: `ListPitch`), so a right-click
    /// below an open caption opens the menu of the row under the pointer.
    public static func panelClick(rightButton: Bool, at point: CGPoint, onScenesTab: Bool, group: SceneGroup?,
                                  listFrame: CGRect, scroll: Double, pitch: ListPitch, count: Int) -> PanelClick {
        guard rightButton else { return .pass }
        guard onScenesTab, canReorder(group: group), listFrame.contains(point),
              let row = pitch.row(atY: point.y - listFrame.minY, scroll: scroll, count: count)
        else { return .swallow }
        return .openRowMenu(row)
    }

    /// Where the row menu's card sits, from the top of the list: below its row when there is room, else
    /// above it, and always inside the list.
    public static func menuTop(rowTop: Double, rowHeight: Double, menuHeight: Double, listHeight: Double) -> Double {
        let below = rowTop + rowHeight - 4
        let y = below + menuHeight <= listHeight - 4 ? below : rowTop - menuHeight + 4
        return max(4, min(y, listHeight - menuHeight - 4))
    }

    // MARK: Play and Next

    /// What the Next button does: queue the scene, or — pressed again while it is queued — take it out.
    public enum QueueAct: Equatable, Sendable { case enqueue, dequeue }

    public static func nextPress(_ name: String, queue: [String]) -> QueueAct {
        queue.contains(name) ? .dequeue : .enqueue
    }

    /// The scene's place in the queue, counting from 1; nil when it is not queued.
    public static func queuePlace(_ name: String, queue: [String]) -> Int? {
        queue.firstIndex(of: name).map { $0 + 1 }
    }

    /// Next, carried out on the Director (the host does this and logs it).
    public static func pressNext(_ name: String, on director: Director) -> QueueAct {
        let act = nextPress(name, queue: director.queue)
        switch act {
        case .enqueue: director.enqueue(name)
        case .dequeue: director.dequeue(name)
        }
        return act
    }

    // MARK: The two choices

    /// "When a scene's minutes are up: go to the next" (true) or "stay until Space" (false), as it is
    /// true now: whether anything moves on by itself — `advance` on, and some scene she plays has minutes
    /// above 0, its own or the usual ones. So her file from before `advance`, `{ "rotateMinutes": 0 }`,
    /// reads as staying, which is what it does.
    public static func movesOn(_ config: AmbientConfig) -> Bool { movesOn(config, in: .registered) }

    static func movesOn(_ config: AmbientConfig, in catalog: SceneCatalog) -> Bool {
        config.advance && config.playable(in: catalog).contains { config.minutes(for: $0.name) > 0 }
    }

    /// The usual minutes worth remembering for "go to the next" later: hers while they are not 0.
    public static func minutesToRemember(_ config: AmbientConfig) -> Double? {
        config.rotateMinutes > 0 ? config.rotateMinutes : nil
    }

    /// The fallback when neither she nor the default file gives usual minutes above 0.
    public static let fallbackMinutes = 10.0

    /// Sets the choice (A1-1). Staying is `advance = false`: nothing moves on by itself, whatever any
    /// scene's minutes say, and no minutes are touched — so going on again (`advance = true`) brings every
    /// scene's minutes back exactly as they were. Only where going on would still move nothing — the
    /// usual minutes at 0, as in a file from before `advance`, and no scene with minutes of its own — are
    /// the usual minutes brought back: `last` (hers before, `minutesToRemember`), else the default
    /// file's, else ten.
    public static func setMovesOn(_ on: Bool, _ config: AmbientConfig, defaults: AmbientConfig, last: Double?) -> AmbientConfig {
        setMovesOn(on, config, defaults: defaults, last: last, in: .registered)
    }

    static func setMovesOn(_ on: Bool, _ config: AmbientConfig, defaults: AmbientConfig, last: Double?,
                           in catalog: SceneCatalog) -> AmbientConfig {
        var c = config
        c.advance = on
        guard on, !movesOn(c, in: catalog), c.rotateMinutes <= 0 else { return c }
        let candidates = [last, defaults.rotateMinutes, fallbackMinutes].compactMap { $0 }
        c.rotateMinutes = candidates.first { $0 > 0 && $0.isFinite } ?? fallbackMinutes
        return c
    }

    /// "Order: in this order" (false) or "shuffled" (true).
    public static func setShuffled(_ on: Bool, _ config: AmbientConfig) -> AmbientConfig {
        var c = config
        c.shuffle = on
        return c
    }

    // MARK: What is true now (the footer and the row marks)

    public struct ShowNow: Equatable, Sendable {
        /// The scene on screen — or, while one dissolves in, that one (what she just asked for is
        /// marked at once).
        public var now: String
        /// What `next()` would show now (`Director.upNext`).
        public var upNext: String
        /// The queue, in the order it will play.
        public var queue: [String]

        public init(now: String, upNext: String, queue: [String]) {
            self.now = now
            self.upNext = upNext
            self.queue = queue
        }
    }

    public static func now(of director: Director) -> ShowNow {
        ShowNow(now: director.incomingName ?? director.currentName, upNext: director.upNext, queue: director.queue)
    }

    /// What the panel calls a scene: its type's title, or the name itself if it is not registered.
    public static func title(_ name: String) -> String {
        SceneRegistry.type(named: name)?.title ?? name
    }

    /// The scene's group (nil when it is not registered).
    public static func group(_ name: String) -> SceneGroup? {
        SceneRegistry.type(named: name)?.group
    }

    /// The scene's one-line summary, as its type gives it ("" when it is not registered).
    public static func summary(_ name: String) -> String {
        SceneRegistry.type(named: name)?.summary ?? ""
    }

    /// The quiet line under a row's title (VX-1043): its group, then its summary — "Seasons · A year in a
    /// valley: …" — so what a scene is, and what a click does in it, is on the face (a hover hint is never
    /// seen over the show). Either part alone where the other is missing.
    public static func caption(_ name: String) -> String {
        [group(name)?.title ?? "", summary(name)].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
