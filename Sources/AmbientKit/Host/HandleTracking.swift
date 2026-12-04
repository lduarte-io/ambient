import Foundation

/// The ≡ handle's press as AppKit follows it (VX-1042): the handle takes its own mouse-down and reads the
/// rest of the press — the drags, the release AND the key-downs — from the application's own event queue
/// for as long as the button is down, the classic tracking shape. A key pressed mid-drag therefore reaches
/// the panel's own key rules (`BrowserRules.panelKey`, then `KeyRule.pane`) as any other key-down does,
/// rather than being lost inside a gesture: at two live looks a raw Esc posted with the button held never
/// reached the panel while the handle was a SwiftUI drag gesture, so `HandlePress` never heard it.
///
/// This is what each of those events means for the panel's model; the model's rules (`HandlePress`,
/// `RowLift`, `BrowserRules`) decide everything else. Points are the panel's, top-left (as the list's
/// frame and a right-click are read).
public struct HandleTracking: Equatable, Sendable {
    /// How far the pointer must move from the press before the press is a drag — the drag gesture's
    /// minimum distance before it, so a scripted drag lifts exactly as it did. A smaller wobble is a click.
    public static let dragThreshold = 3.0

    /// Where the button went down.
    public let start: CGPoint
    /// The pointer has moved `dragThreshold` from the press: every move from here on carries the row.
    public private(set) var dragging = false

    public init(pressedAt start: CGPoint) { self.start = start }

    /// What one event of the press tells the model.
    public enum Act: Equatable, Sendable {
        /// Nothing yet (a move inside the threshold).
        case none
        /// The handle moved: its travel since the press (points, down positive) and where the pointer is
        /// (`PanelModel.handleMoved`; the first one lifts the row).
        case moved(travel: Double, pointer: CGPoint)
        /// Let go after a drag, at `pointer` (`PanelModel.handleReleased`: inside the list it lands, outside
        /// it goes back; after Esc nothing lands).
        case released(pointer: CGPoint)
        /// Let go without ever dragging: a click on the handle, which selects its row as a click anywhere on
        /// the row does.
        case clicked
        /// A key went down while the button was held: it goes to the panel's own key handling exactly as a
        /// key-down outside a press does (Esc during a lift puts the row back).
        case key(code: UInt16)
    }

    /// The pointer moved to `point` with the button down.
    public mutating func dragged(to point: CGPoint) -> Act {
        let dx = Double(point.x - start.x), dy = Double(point.y - start.y)
        guard dx.isFinite, dy.isFinite else { return .none }
        if !dragging, (dx * dx + dy * dy).squareRoot() < Self.dragThreshold { return .none }
        dragging = true
        return .moved(travel: dy, pointer: point)
    }

    /// The button came up at `point`: the press is over.
    public func released(at point: CGPoint) -> Act {
        dragging ? .released(pointer: point) : .clicked
    }

    /// A key went down, key code `code`, while the button was held.
    public func keyDown(_ code: UInt16) -> Act { .key(code: code) }

    /// Whether a key-down during `press` is logged (`LIFT    key CODE down during the press`): only while the
    /// press has lifted — a row lifted now, or one Esc put back earlier in this same press — so a live look
    /// can tell "the key never came" from "the key came and the row moved anyway".
    public static func logsKey(during press: HandlePress) -> Bool { press.lift != nil || press.heldBack }
}
