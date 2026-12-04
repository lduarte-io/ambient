import Foundation

/// One row lifted by its handle (V1-1): the lift's whole state, as a value. The handle's press feeds it the
/// pointer's travel and the list its scrolling, and the view reads where every row is drawn; the drop is its
/// `landing`, or nothing when it is let go outside the list.
public struct RowLift: Equatable, Sendable {
    public let name: String
    /// The row it was lifted from, in the list as it stands.
    public let start: Int
    public let count: Int
    public let rowHeight: Double
    /// The list's scroll when it was lifted, and now.
    public let startScroll: Double
    public var scroll: Double
    /// How far the pointer has moved, up or down, since the press (points, down positive).
    public var pointerTravel = 0.0

    public init(name: String, start: Int, count: Int, rowHeight: Double, scroll: Double) {
        self.name = name
        self.start = start
        self.count = count
        self.rowHeight = rowHeight
        self.startScroll = scroll
        self.scroll = scroll
    }

    /// How far the row has travelled through the list: the pointer's travel and the scrolling under it.
    public var travel: Double { pointerTravel + (scroll - startScroll) }

    /// Where it would land if let go now.
    public var landing: Int { BrowserRules.landingIndex(from: start, travel: travel, rowHeight: rowHeight, count: count) }

    /// How far the row at `index` is drawn from its place: the lifted row follows the pointer; the rest
    /// stand aside to open the gap.
    public func offset(ofRow index: Int) -> Double {
        index == start ? travel : Double(BrowserRules.gapShift(row: index, lifted: start, landing: landing)) * rowHeight
    }

    /// Let go: where it lands, or nil — put back where it was — outside the list.
    public func drop(insideList: Bool) -> Int? { insideList ? landing : nil }
}

/// The handle's whole PRESS, from the mouse button going down in the panel to the next time it does, and
/// the lift it may carry (VX-1042). Esc while a row is lifted puts it back and holds the rest of that
/// press: nothing lifts and nothing lands until a new press begins, whatever the pointer does before the
/// button goes down again. The hold belongs to the press and is let go only by a new one (`began`) — when
/// the handle was a SwiftUI drag gesture, a raw Esc posted with the button held at the second live look
/// left the panel open, as it should, but the release still dropped the row and saved her order: the old
/// hold was let go when that gesture ended (and at the release), so a gesture that ended and began again
/// inside the one press lifted the row afresh. The handle's press is now followed by AppKit itself
/// (`HandleTracking`).
public struct HandlePress: Equatable, Sendable {
    /// The row lifted by its handle, while one is.
    public private(set) var lift: RowLift?
    /// Esc put this press's row back: until the next press, nothing lifts and nothing lands.
    public private(set) var heldBack = false

    public init() {}

    /// The mouse button went down in the panel: a new press. This, and only this, lets the hold go.
    public mutating func began() { heldBack = false }

    /// The handle moved `travel` points since the press (down positive): the first move lifts `fresh`,
    /// the row under the handle; every move carries the lifted row — unless Esc has held this press.
    /// True when this move lifted the row.
    @discardableResult
    public mutating func moved(travel: Double, lifting fresh: RowLift?) -> Bool {
        guard !heldBack else { return false }
        var lifted = false
        if lift == nil {
            guard let fresh else { return false }
            lift = fresh
            lifted = true
        }
        lift?.pointerTravel = travel
        return lifted
    }

    /// The list scrolled under the lifted row.
    public mutating func scrolled(to offset: Double) { lift?.scroll = offset }

    /// Esc while a row is lifted: it goes back where it was, and the press is held. False, and nothing
    /// held, with no row lifted.
    @discardableResult
    public mutating func escape() -> Bool {
        guard lift != nil else { return false }
        lift = nil
        heldBack = true
        return true
    }

    /// Let go: the move to make — the row from where it was lifted to where it lands — or nil when
    /// nothing moves (let go outside the list, back where it started, nothing lifted, or the press held
    /// by Esc). The lift is over either way; a hold stays until the next press.
    public mutating func released(insideList: Bool) -> (from: Int, to: Int)? {
        defer { lift = nil }
        guard !heldBack, let held = lift, let to = held.drop(insideList: insideList), to != held.start else { return nil }
        return (held.start, to)
    }

    /// The press ended without a release the handle could place (the panel closed, or its Scenes tab went,
    /// under it; or the release came with no point in the panel to read — `PanelModel.handlePressLost`): the
    /// row goes back. A hold Esc set stays with the press.
    /// True when a row went back.
    @discardableResult
    public mutating func gestureGone() -> Bool {
        guard lift != nil else { return false }
        lift = nil
        return true
    }
}
