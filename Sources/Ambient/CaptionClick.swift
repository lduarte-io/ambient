import AmbientKit
import AppKit
import SwiftUI

// A row caption's own click (her S2-6; CaptionFold): a transparent AppKit view over the caption takes the
// press itself, so nothing beneath it hears it — the row's tap that selects it, and through it any other
// door of the row: a click on the caption unfolds or folds it and does nothing else. The picture's
// double-click, the handle, the buttons and the right button's menu (`Panel.handled`, ahead of every view)
// are where they were. The handle's precedent: RowHandle.swift.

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

    /// The press is the caption's: taken here, it reaches nothing beneath, and neither do its drags.
    override func mouseDown(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) {}

    /// Let go over the caption: a click on it.
    override func mouseUp(with event: NSEvent) {
        guard let model, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        model.captionClicked(name)
    }
}
