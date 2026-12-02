import AmbientKit
import AppKit
import QuartzCore
import SwiftUI

// The icon door's refusal alert, as a panel of its own rather than NSAlert (the live look's V1-3: the
// NSAlert stayed behind the terminal, never had the keyboard, and waited for a click). This one:
//   - is a non-activating panel at the modal-panel level, ordered front regardless of which app is
//     active, and made key — so it shows above other apps' windows, and Return or Esc dismisses it even
//     where the system declines the app's own activation (a launch from a terminal, VX-531);
//   - asks for activation as the old alert did (the icon door only; the command road never comes here);
//   - goes by itself after `RefusalAlert.closesAfterSeconds`, and says so;
//   - posts nothing, taps nothing, takes no assertion (rail 4).
// What it says, which keys dismiss it and when it goes are RefusalAlert's pure rules.

@MainActor
final class RefusalPanel: NSPanel {
    /// The one alert up, kept alive while it is.
    private static var shown: RefusalPanel?
    private var onClose: ((RefusalAlert.Closing) -> Void)?
    private var timer: Timer?
    private let shownAt = CACurrentMediaTime()

    /// Puts the alert up; `done` runs once, when it is dismissed or goes by itself.
    static func present(title: String, text: String, then done: @escaping (RefusalAlert.Closing) -> Void) {
        let panel = RefusalPanel(title: title, text: text)
        panel.onClose = done
        shown = panel
        panel.bringForward()
    }

    private init(title: String, text: String) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 180),
                   styleMask: [.titled, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
        self.title = title
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isFloatingPanel = true
        level = .modalPanel
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        animationBehavior = .alertPanel
        let host = NSHostingView(rootView: RefusalView(title: title, text: text) { [weak self] in self?.finish(.pressed) })
        contentView = host
        setContentSize(host.fittingSize)
    }

    override var canBecomeKey: Bool { true }

    /// Return, Enter or Esc dismisses it, whichever control has the keyboard.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, RefusalAlert.dismisses(KeyPress(event)) { return finish(.pressed) }
        super.sendEvent(event)
    }

    private func bringForward() {
        if let screen = builtInScreen() ?? NSScreen.main {
            let area = screen.visibleFrame
            setFrameOrigin(NSPoint(x: (area.midX - frame.width / 2).rounded(), y: (area.midY - frame.height / 2 + area.height / 6).rounded()))
        }
        NSApp.activate(ignoringOtherApps: true)
        orderFrontRegardless()
        makeKey()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if RefusalAlert.isDue(openFor: CACurrentMediaTime() - self.shownAt) { self.finish(.byItself) }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func finish(_ how: RefusalAlert.Closing) {
        guard let done = onClose else { return }
        onClose = nil
        timer?.invalidate()
        timer = nil
        orderOut(nil)
        RefusalPanel.shown = nil
        done(how)
    }
}

/// The alert's face: the app's icon, the title, what happened and that it will go by itself, and OK.
private struct RefusalView: View {
    let title: String
    let text: String
    let ok: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.headline)
                    Text(text).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack {
                Spacer()
                Button("OK", action: ok)
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
            }
        }
        .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 16)
        .frame(width: 420)
    }
}
