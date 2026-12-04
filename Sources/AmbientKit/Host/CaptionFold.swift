import Foundation

/// The row caption a click unfolds (her S2-6; VX-1043, notes/vx-1152-plan.md, Unit C2). A row of the
/// Scenes tab shows "‹Group› · ‹the scene's own summary›" cut at two lines (`BrowserRules.caption`); a
/// click on the caption shows the whole of it in place, the row growing to fit, and a second click on it,
/// or a click on another row's caption, folds it back: one open at a time, nothing saved. The click is the
/// caption's own and does nothing else a click on the row does — it selects nothing, plays nothing, opens
/// no menu and lifts nothing (the app's `CaptionClick` takes it before the row hears it). The panel's model
/// keeps this value for as long as the panel is open.
public struct CaptionFold: Equatable, Sendable {
    /// The row whose caption is open, while one is.
    public private(set) var open: String?
    /// How much taller than the list's pitch the open row is drawn, as last measured (points, never
    /// negative); 0 until the face has measured it.
    public private(set) var extra = 0.0

    public init() {}

    /// A click on `row`'s caption: open, it folds; else it opens and any other folds.
    public mutating func clicked(_ row: String) {
        open = open == row ? nil : row
        extra = 0
    }

    /// The open row as the face drew it, `height` points against the list's `pitch`. Only the open row's
    /// height counts.
    public mutating func measured(_ row: String, height: Double, pitch: Double) {
        guard row == open, height.isFinite, pitch.isFinite else { return }
        extra = max(0, height - pitch)
    }

    /// A row lifted by its handle: its own open caption folds, so it travels at the list's pitch, which is
    /// what a lift's arithmetic reads (`RowLift`). Another row's open caption stays open.
    public mutating func lifted(_ row: String) {
        guard row == open else { return }
        open = nil
        extra = 0
    }
}

/// The Scenes list as it is drawn: every row one pitch tall (`ThumbnailPlan.rowHeight`) but the row whose
/// caption is open (`CaptionFold`), `extra` points taller. What reads a row's place from a point, or a
/// point from a row — a right-click's row, the row menu's place, the scroll that brings a moved row into
/// view — reads it here, so an open caption never sends a click to the wrong row.
public struct ListPitch: Equatable, Sendable {
    public let rowHeight: Double
    /// The open row's index in the list as it stands (nil: none open, or not in this list).
    public let open: Int?
    /// How much taller the open row is drawn (points, never negative).
    public let extra: Double

    public init(rowHeight: Double, open: Int? = nil, extra: Double = 0) {
        self.rowHeight = rowHeight
        self.open = open
        self.extra = extra.isFinite ? max(0, extra) : 0
    }

    /// Where row `index` begins, from the top of the list: below the open row, `extra` further down.
    public func top(ofRow index: Int) -> Double {
        Double(index) * rowHeight + (open.map { index > $0 } == true ? extra : 0)
    }

    /// How tall row `index` is drawn.
    public func height(ofRow index: Int) -> Double {
        rowHeight + (index == open ? extra : 0)
    }

    /// The row under a point `y` points below the list's top edge, the list scrolled `scroll` points; nil
    /// past the last row.
    public func row(atY y: Double, scroll: Double, count: Int) -> Int? {
        guard y.isFinite, scroll.isFinite, rowHeight > 0, y >= 0 else { return nil }
        var at = y + scroll
        if let k = open, extra > 0 {
            let top = Double(k) * rowHeight
            // Anywhere on the open row is that row; below it, the list is `extra` further down.
            if at >= top + rowHeight + extra { at -= extra } else if at >= top { at = top + rowHeight / 2 }
        }
        let index = (at / rowHeight).rounded(.down)
        guard index >= 0, index < Double(count) else { return nil }
        return Int(index)
    }
}
