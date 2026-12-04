import AmbientKit
import AppKit
import SwiftUI

// A row caption's own click (her S2-6; CaptionFold): a transparent AppKit view over the caption takes the
// whole press itself, as the handle does (RowHandle.swift) — the mouse-down, then its drags and its release
// read from the application's own event queue for as long as the button is down — so nothing of the press
// after the mouse-down passes through the window, where the row's own tap can see it (the fourth live
// look's L4-1: a caption's click, its release left to the window, also selected its row). A click on the
// caption unfolds or folds it and does nothing else. The picture's double-click, the handle, the buttons and
// the right button's menu (`Panel.handled`, ahead of every view) are where they were. A key pressed while
// the button is down waits in the queue until the release.

struct CaptionClick: NSViewRepresentable {
    let model: PanelModel
    let name: String

    func makeNSView(context: Context) -> CaptionClickView { CaptionClickView() }

    func updateNSView(_ view: CaptionClickView, context: Context) {
        view.model = model
        view.name = name
    }
}

final class CaptionClickView: NSView {
    weak var model: PanelModel?
    var name = ""

    /// The whole press, from this mouse-down to its release, read here and dequeued: let go over the
    /// caption, the panel still up, it is a click on it; let go anywhere else, nothing.
    override func mouseDown(with event: NSEvent) {
        while true {
            guard let next = NSApp.nextEvent(matching: [.leftMouseDragged, .leftMouseUp], until: .distantFuture,
                                             inMode: .eventTracking, dequeue: true)
            else { continue }
            guard next.type == .leftMouseUp else { continue }
            if let model, let window, window.isVisible, next.window === window,
               bounds.contains(convert(next.locationInWindow, from: nil)) {
                model.captionClicked(name)
            }
            return
        }
    }

    /// Whatever else of a press reaches this view stops here (NSView's own would hand it up to the row).
    override func mouseDragged(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {}
}
