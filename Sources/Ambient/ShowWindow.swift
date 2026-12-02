import AmbientKit
import AppKit

// MARK: Window

final class AmbientWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    /// A key-down that found no view (the view lost first responder somehow) still goes to KeyRule.
    override func keyDown(with event: NSEvent) { (contentView as? AmbientView)?.keyDown(with: event) }
    /// The end of the responder chain: an unanswered event never beeps.
    override func noResponder(for eventSelector: Selector) {}
}

extension KeyPress {
    init(_ event: NSEvent) {
        let flags = event.modifierFlags
        self.init(keyCode: event.keyCode, characters: event.charactersIgnoringModifiers ?? "",
                  command: flags.contains(.command), control: flags.contains(.control),
                  option: flags.contains(.option), isRepeat: event.isARepeat)
    }
}

/// Everything that reaches the show's window stops here, so nothing she types or clicks lands in an app
/// hidden behind it. Key-downs go to the host, which asks KeyRule; nothing here calls super, so no key
/// ever beeps. Only key-downs and the mouse are overridden: the system-defined events (brightness,
/// volume, media keys) are handled by the system before any app sees them, and Ambient installs no
/// event tap or monitor that could see or stop them, so they keep working while the show is up. (With
/// "Use F1, F2, etc. keys as standard function keys" turned on, a bare F1 is an ordinary key and is
/// swallowed like any other; fn-F1 is still the brightness key.)
final class AmbientView: NSView {
    var onKey: (KeyPress) -> Void = { _ in }
    /// The pointer, in this view's coordinates: where it is, and whether it clicked there.
    var onPointer: (CGPoint, _ clicked: Bool) -> Void = { _, _ in }
    var onPointerExit: () -> Void = {}
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func keyDown(with event: NSEvent) { onKey(KeyPress(event)) }
    /// Chords with ⌘ come here first. Taking every one keeps them from a menu (there is no Quit to find)
    /// and from the beep an unanswered chord earns.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown, window?.isKeyWindow == true else { return false }
        onKey(KeyPress(event))
        return true
    }
    override func keyUp(with event: NSEvent) {}
    override func flagsChanged(with event: NSEvent) {}

    // The mouse never ends the show: it plays with the scene. Moves, drags and clicks go to the host
    // (which hands them to the scene in scene pixels); the scroll wheel is swallowed.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    private func at(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }
    override func mouseMoved(with event: NSEvent) { onPointer(at(event), false) }
    override func mouseDragged(with event: NSEvent) { onPointer(at(event), false) }
    override func rightMouseDragged(with event: NSEvent) { onPointer(at(event), false) }
    override func otherMouseDragged(with event: NSEvent) { onPointer(at(event), false) }
    override func mouseExited(with event: NSEvent) { onPointerExit() }
    override func mouseDown(with event: NSEvent) { onPointer(at(event), true) }
    override func rightMouseDown(with event: NSEvent) { onPointer(at(event), true) }
    override func otherMouseDown(with event: NSEvent) { onPointer(at(event), true) }
    override func mouseUp(with event: NSEvent) {}
    override func rightMouseUp(with event: NSEvent) {}
    override func otherMouseUp(with event: NSEvent) {}
    override func scrollWheel(with event: NSEvent) {}
}
