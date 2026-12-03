import AmbientKit
import AppKit
import SwiftUI

// The ≡ handle's press, followed by AppKit itself (VX-1042). The handle takes its own mouse-down and reads
// the rest of the press — the drags, the release and the key-downs — from the application's own event
// queue for as long as the button is down: the classic tracking shape. At two live looks, while the handle
// was a SwiftUI drag gesture, a raw Esc posted with the button held never reached the panel, so the rule
// that puts the row back never heard it. Here each key-down of the press is handed to the application as
// any key-down is (`NSApp.sendEvent`), so it reaches `Panel.handled` — `BrowserRules.panelKey`, then
// `KeyRule.pane` — exactly as a key outside a press does: Esc during a lift puts the row back
// (`HandlePress`), every other key waits for the drop. What each event means is `HandleTracking`; what it
// does to the order is the model's rules (`HandlePress`, `RowLift`, `BrowserRules`), unchanged.
//
// Nothing about input is added to the rails (rail 4): no tap, no monitor, no read of the keyboard from the
// system — only the events the window server already delivers to this app.

/// The handle's hit area: transparent, over the ≡ glyph, taking the mouse only while re-ordering is
/// offered (under All).
struct RowHandle: NSViewRepresentable {
    let model: PanelModel
    let name: String
    let enabled: Bool

    func makeNSView(context: Context) -> RowHandleView { RowHandleView() }

    func updateNSView(_ view: RowHandleView, context: Context) {
        view.model = model
        view.name = name
        view.enabled = enabled
    }
}

final class RowHandleView: NSView {
    weak var model: PanelModel?
    var name = ""
    /// Under a group chip the handle takes no mouse: the click falls through to the row beneath.
    var enabled = false {
        didSet { if enabled != oldValue { window?.invalidateCursorRects(for: self) } }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { enabled ? super.hitTest(point) : nil }

    /// The open hand while re-ordering is offered, as the handle always showed.
    override func resetCursorRects() {
        if enabled { addCursorRect(bounds, cursor: .openHand) }
    }

    /// The whole press, from this mouse-down to its release. `Panel.sendEvent` has already told the model
    /// a press began (`pressBegan`) before this view hears it.
    override func mouseDown(with event: NSEvent) {
        guard enabled, let model, let panel = window as? Panel, let start = panel.panelPoint(event) else { return }
        let name = self.name
        var press = HandleTracking(pressedAt: start)
        while true {
            guard let next = NSApp.nextEvent(matching: [.leftMouseDragged, .leftMouseUp, .keyDown],
                                             until: .distantFuture, inMode: .eventTracking, dequeue: true)
            else { continue }
            // The panel closed under the press, or its Scenes tab went (a key turned the tab or closed the
            // panel while nothing was lifted — while a row is lifted every key but Esc waits): the press is
            // over without its release. The event is handed on as if the press had never read it, and a
            // row still lifted goes back.
            guard window === panel, panel.isVisible, model.tab == .scenes else {
                NSApp.sendEvent(next)
                model.handlePressLost()
                return
            }
            switch next.type {
            case .leftMouseDragged:
                guard let point = panel.panelPoint(next) else { continue }
                if case let .moved(travel, pointer) = press.dragged(to: point) {
                    model.handleMoved(name, travel: travel, pointer: pointer)
                }
            case .leftMouseUp:
                guard let point = panel.panelPoint(next) else {
                    model.handlePressLost()
                    return
                }
                switch press.released(at: point) {
                case let .released(pointer): model.handleReleased(at: pointer)
                case .clicked: model.select(name)
                case .none, .moved, .key: break
                }
                return
            case .keyDown:
                if case let .key(code) = press.keyDown(next.keyCode) { model.keyDownDuringPress(code) }
                NSApp.sendEvent(next)
            default:
                NSApp.sendEvent(next)
            }
        }
    }
}
