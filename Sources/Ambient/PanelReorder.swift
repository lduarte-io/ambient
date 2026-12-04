import AmbientKit
import AppKit
import SwiftUI

// Re-ordering the scenes by hand (the live look's V1-1). Never the system drag — its image is drawn in a
// window at layer 500, beneath the show and the panel, so nothing was seen moving and the drop did
// nothing. Three roads, all inside the panel's own window and all through BrowserRules.moveRow, so her
// order is saved sparse and logged (ORDER) exactly as a drop always was:
//   - the ≡ handle: pressed and moved, the row lifts and follows the pointer while the others open the
//     gap (RowLift); let go inside the list it lands there, Esc or letting go outside puts it back (and
//     after Esc nothing more lifts or lands until the button goes down again — HandlePress, VX-1042);
//     held near the list's top or bottom edge the list scrolls under it. The press is followed by AppKit
//     itself, keys included (RowHandle.swift);
//   - the row's menu (its "…" button, or a right-click on the row): Move to top, up, down, to bottom —
//     drawn inside the panel, since a system menu opens at layer 101, beneath the show;
//   - ⌥↑ and ⌥↓ on the selected row.
// Only under All: a filtered list cannot say where a row lands among the rows it hides.

extension PanelModel {
    /// The list's scroll: its offset, its content's height and the height that shows.
    struct ListScroll: Equatable {
        var offset = 0.0
        var content = 0.0
        var viewport = 0.0
    }

    var hasSelectedRow: Bool { canReorder && selected.map(rows.contains) == true }

    func select(_ name: String) { selected = name }

    // MARK: The handle

    /// A mouse button went down in the panel (`Panel.sendEvent`, before anything in it hears the press):
    /// a new press, so whatever Esc held the last one to is let go (VX-1042).
    func pressBegan() {
        if press.heldBack { press.began() }
    }

    /// The handle's drag moved (the pointer's travel since the press, and where it is): the first move
    /// lifts the row, every move carries it — unless Esc has held this press (HandlePress). A lift is
    /// logged as it begins, so a live look can see the press it follows.
    func handleMoved(_ name: String, travel: Double, pointer: CGPoint) {
        guard canReorder, !press.heldBack else { return }
        let fresh = press.lift == nil
            ? rows.firstIndex(of: name).map { RowLift(name: name, start: $0, count: rows.count, rowHeight: rowHeight, scroll: scroll.offset) }
            : nil
        var p = press
        let lifted = p.moved(travel: travel, lifting: fresh)
        guard p.lift != nil else { return }
        press = p
        if lifted {
            selected = name
            menuRow = nil
            captions.lifted(name) // its own open caption folds: a lift travels at the list's pitch
            startAutoScroll()
            onLift(name)
        }
        liftPointerY = pointer.y
    }

    /// A key went down while the handle's button was held (RowHandle reads it from the app's queue, then
    /// hands it on to the panel's own key handling). Logged with its code while the press has lifted
    /// (`HandleTracking.logsKey`), so a live look can tell "the key never came" from "the key came and the
    /// row moved anyway".
    func keyDownDuringPress(_ keyCode: UInt16) {
        if HandleTracking.logsKey(during: press) { onPressKey(keyCode) }
    }

    /// Let go: inside the list the row lands where the gap is (her order, saved and logged by the host);
    /// outside it, or after Esc held this press, it goes back and nothing is saved.
    func handleReleased(at pointer: CGPoint) {
        stopAutoScroll()
        guard press.lift != nil else { return }
        var p = press
        if let move = p.released(insideList: listFrame.contains(pointer)) {
            // The rows already stand where the new order puts them: swap without animating, so nothing jumps.
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                config = BrowserRules.moveRow(config, from: move.from, to: move.to, defaults: defaults)
                press = p
            }
        } else {
            withAnimation(.easeOut(duration: 0.18)) { press = p }
        }
    }

    /// Esc while a row is lifted: it goes back, and the rest of that press — until the button goes down
    /// again — lifts nothing and lands nothing (VX-1042). Logged, so a live look can see the Esc arrived.
    func putBack() {
        guard let name = press.lift?.name else { return }
        stopAutoScroll()
        withAnimation(.easeOut(duration: 0.18)) { _ = press.escape() }
        onPutBack(name)
    }

    /// The handle's press ended without a release it could place (the panel closed under it, or its Scenes
    /// tab went, or the release came with no point in the panel to read — RowHandle): a row still lifted
    /// goes back, and nothing lands. A hold Esc set stays with the press (VX-1042).
    func handlePressLost() {
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.press.lift != nil else { return }
                self.stopAutoScroll()
                withAnimation(.easeOut(duration: 0.18)) { _ = self.press.gestureGone() }
            }
        }
    }

    // MARK: The list's scrolling

    func scrolled(_ s: ListScroll) {
        let moved = s.offset != scroll.offset
        scroll = s
        if press.lift != nil { press.scrolled(to: s.offset) }
        if moved, menuRow != nil { menuRow = nil } // the menu belongs where its row was
    }

    private func startAutoScroll() {
        autoScrollTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.autoScrollTick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        autoScrollTimer = timer
    }

    private func stopAutoScroll() {
        autoScrollTimer?.invalidate()
        autoScrollTimer = nil
    }

    /// Held near the list's top or bottom edge, the lifted row scrolls the list under it.
    private func autoScrollTick() {
        guard lift != nil else { return stopAutoScroll() }
        let step = BrowserRules.autoScroll(pointerY: liftPointerY, top: listFrame.minY, bottom: listFrame.maxY)
        guard step != 0 else { return }
        let y = BrowserRules.clampedScroll(scroll.offset + step, content: scroll.content, viewport: scroll.viewport)
        guard y != scroll.offset else { return }
        scrollPosition.scrollTo(y: y)
        scrolled(ListScroll(offset: y, content: scroll.content, viewport: scroll.viewport))
    }

    // MARK: The row's menu and the keys

    func toggleMenu(_ name: String) {
        guard canReorder else { return }
        selected = name
        menuRow = menuRow == name ? nil : name
    }

    func openMenu(_ name: String) {
        guard canReorder else { return }
        selected = name
        menuRow = name
    }

    func closeMenu() { menuRow = nil }

    func canMove(_ name: String, _ move: BrowserRules.RowMove) -> Bool {
        guard canReorder, let i = rows.firstIndex(of: name) else { return false }
        return BrowserRules.target(move, index: i, count: rows.count) != nil
    }

    /// A menu item, or ⌥↑ ⌥↓: the row moves, stays selected, and stays in view.
    func move(_ name: String, _ move: BrowserRules.RowMove) {
        guard canReorder else { return }
        menuRow = nil
        selected = name
        let new = BrowserRules.moveRow(config, named: name, move, defaults: defaults)
        guard new != config else { return }
        withAnimation(.easeOut(duration: 0.18)) { config = new }
        if let i = rows.firstIndex(of: name),
           let y = BrowserRules.scrollToShow(row: i, pitch: pitch, scroll: scroll.offset,
                                             viewport: scroll.viewport, content: scroll.content) {
            withAnimation(.easeOut(duration: 0.18)) { scrollPosition.scrollTo(y: y) }
        }
    }

    func moveSelected(_ move: BrowserRules.RowMove) {
        guard hasSelectedRow, let name = selected else { return }
        self.move(name, move)
    }

    /// A mouse-down at a point of the panel (top-left coordinates), as `BrowserRules.panelClick` reads it
    /// from the tab, the chip and the list as it is drawn (an open caption's row taller): the left button's
    /// passes, the right button's opens its row's menu on a row of the Scenes tab under All and is
    /// swallowed everywhere else.
    func click(atPanelPoint p: CGPoint, rightButton: Bool) -> BrowserRules.PanelClick {
        BrowserRules.panelClick(rightButton: rightButton, at: p, onScenesTab: tab == .scenes, group: filter,
                                listFrame: listFrame, scroll: scroll.offset, pitch: pitch, count: rows.count)
    }

    /// A right-click's row (its index under All): that row's menu.
    func openMenu(atRow index: Int) {
        let list = rows
        guard list.indices.contains(index) else { return }
        openMenu(list[index])
    }
}
