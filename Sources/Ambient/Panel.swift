import AmbientKit
import AppKit
import SwiftUI

// The panel (R-997-5 "something i can open and dismiss", P-997-2; VX-1008 and notes/vx-1035-plan.md §4.1):
// ONE small floating panel over the show with three tabs, Scenes, Settings and Clips (R-1035-6: saving a
// clip; reached by its tab — no key of its own). Tab or G opens it on
// Scenes, ⌘, or S on Settings, and shows the cursor; its close button, Esc or ⌘W dismisses it, and the
// show goes on with the cursor hidden again (a second Esc ends the show). Calm and dark, like the show.

struct PanelView: View {
    @ObservedObject var model: PanelModel
    /// The clip being written shows on the Clips tab's own label ("Clips 40%"), from whichever tab is open.
    @ObservedObject var clips: ClipStore

    var body: some View {
        VStack(spacing: 0) {
            Picker("Show", selection: $model.tab) {
                ForEach(PanelTab.allCases) { tab in
                    Text(tab == .clips ? clips.job.tabTitle : tab.title).monospacedDigit().tag(tab)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .fixedSize()
            .padding(.top, 10).padding(.bottom, 8)
            Divider()
            switch model.tab {
            case .scenes: ScenesTab(model: model)
            case .settings: SettingsTab(model: model)
            case .clips: ClipsTab(model: model, clips: clips)
            }
        }
        .frame(width: Panel.size.width, height: Panel.size.height)
    }
}

/// The floating panel. Its keys go through KeyRule first, so Esc and ⌘W always dismiss it — even from
/// inside a text field — ⌘, turns it to Settings, and ⌘Q does nothing (only Esc ends the show).
final class Panel: NSPanel, NSWindowDelegate {
    static let size = CGSize(width: 700, height: 680)
    var onClose: () -> Void = {}
    let model: PanelModel

    init(model: PanelModel, over show: NSWindow) {
        self.model = model
        super.init(contentRect: NSRect(origin: .zero, size: Self.size),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Ambient"
        appearance = NSAppearance(named: .darkAqua) // a calm dark panel over a dark show
        isFloatingPanel = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: show.level.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        animationBehavior = .none
        contentView = NSHostingView(rootView: PanelView(model: model, clips: model.clips))
        delegate = self
        let screen = show.screen?.frame ?? show.frame
        setFrameOrigin(NSPoint(x: (screen.midX - frame.width / 2).rounded(), y: (screen.midY - frame.height / 2).rounded()))
    }

    override var canBecomeKey: Bool { true }

    private func handled(_ event: NSEvent) -> Bool {
        switch event.type {
        case .rightMouseDown:
            // A right-click opens a row's menu (drawn inside the panel) on a row of the Scenes tab under
            // All, and is swallowed everywhere else, so AppKit never opens a system context menu, which
            // would open beneath the show (BrowserRules.panelClick; ladder round 1, m2).
            guard let p = panelPoint(event) else { return true }
            switch model.click(atPanelPoint: p, rightButton: true) {
            case .openRowMenu(let row): model.openMenu(atRow: row)
            case .swallow, .pass: break
            }
            return true
        case .rightMouseUp, .rightMouseDragged:
            return true // the right button is the row menu's alone
        case .keyDown:
            break
        default:
            return false
        }
        let key = KeyPress(event)
        // The re-ordering's keys first (BrowserRules.panelKey): a lift waits for its drop and Esc puts it
        // back; an open row menu takes Esc; ⌥↑ ⌥↓ move the selected row unless a field is being typed in.
        switch BrowserRules.panelKey(key, lifting: model.lift != nil, menuOpen: model.menuRow != nil,
                                     rowSelected: model.tab == .scenes && model.hasSelectedRow, typing: firstResponder is NSText) {
        case .cancelLift: model.putBack(); return true
        case .swallow: return true
        case .closeMenu: model.closeMenu(); return true
        case .moveRow(let move): model.moveSelected(move); return true
        case .pass: break
        }
        switch KeyRule.pane(key) {
        case .closeSettings: close(); return true
        case .openSettings: model.tab = .settings; return true
        case .swallow: return true
        default: return false
        }
    }

    /// Where an event is in the panel's content, top-left, in the coordinates the SwiftUI face measures
    /// its list in (`.global`: the hosting view's own) — a right-click's, and every point of the handle's
    /// press, which may be let go outside the panel (an event of another window, or of none, is placed
    /// through the screen).
    func panelPoint(_ event: NSEvent) -> CGPoint? {
        guard let view = contentView else { return nil }
        let inWindow = event.window === self ? event.locationInWindow
            : convertPoint(fromScreen: event.window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow)
        let p = view.convert(inWindow, from: nil)
        return CGPoint(x: p.x, y: view.isFlipped ? p.y : view.bounds.height - p.y)
    }

    /// The panel's text fields edit through a field editor that never drags its selection out and opens
    /// no context menu: nothing in the panel starts a system drag or opens a system menu, both of which
    /// the window server draws beneath the show (V1-1, V1-2; ladder round 1, m2).
    private lazy var fieldEditor: PanelFieldEditor = {
        let editor = PanelFieldEditor(frame: .zero)
        editor.isFieldEditor = true
        editor.menu = nil
        return editor
    }()

    func windowWillReturnFieldEditor(_ sender: NSWindow, to client: Any?) -> Any? {
        client is NSTextField ? fieldEditor : nil
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        handled(event) || super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        // A new press, before anything in the panel hears it: whatever Esc held the last press to is let
        // go here, and only here (HandlePress; VX-1042).
        if event.type == .leftMouseDown { model.pressBegan() }
        if handled(event) { return }
        super.sendEvent(event)
    }

    /// A key nothing in the panel wants is dropped without a beep.
    override func noResponder(for eventSelector: Selector) {}

    func windowWillClose(_ notification: Notification) {
        // Let a field being edited hand its value over before the panel goes.
        makeFirstResponder(nil)
        onClose()
    }
}

/// The panel's field editor: its selected text cannot be dragged away (a drag of it would be a system
/// drag session, drawn beneath the show), and it answers no context menu — AppKit's Cut, Copy, Paste and
/// Spelling menu is a system menu, which opens at layer 101, beneath the show; cut, copy and paste stay on
/// their keys (the Edit menu's key equivalents). Everything else is the standard editor's.
final class PanelFieldEditor: NSTextView {
    override func dragSelection(with event: NSEvent, offset mouseOffset: NSSize, slideBack: Bool) -> Bool { false }
    override func menu(for event: NSEvent) -> NSMenu? { nil }
    override class var defaultMenu: NSMenu? { nil }
}

/// An agent app has no menu bar, but the panel's text fields still find cut, copy, paste and undo
/// through the main menu's key equivalents. There is deliberately no Quit here.
@MainActor
func installEditMenu() {
    let main = NSMenu()
    main.addItem(NSMenuItem()) // the (empty) app menu
    let editItem = NSMenuItem()
    let edit = NSMenu(title: "Edit")
    edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
    edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
    edit.addItem(.separator())
    edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
    editItem.submenu = edit
    main.addItem(editItem)
    NSApp.mainMenu = main
}
