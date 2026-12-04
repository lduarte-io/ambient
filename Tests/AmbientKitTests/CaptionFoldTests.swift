import Foundation
import Testing
@testable import AmbientKit

// Her S2-6 (notes/vx-1152-plan.md, Unit C2): "i think the cutoff is fine ? can we make it so you can click on
// it to expand it?" A row's caption stays cut at two lines; a click on it shows the whole of it in place, the
// row growing to fit; a second click, or a click on another row's caption, folds it back. One open at a time,
// nothing saved, and the click does nothing else a click on the row does. The rule is `CaptionFold`; the list
// as it is then drawn — the open row taller — is `ListPitch`, which the right-click, the row menu's place and
// the scroll after a move read.

@Suite struct CaptionFoldTests {
    /// A click on a caption unfolds it; a second click on it folds it back. RED ON OLD (behavioural revert R5:
    /// a click only ever unfolds): the second click leaves it open.
    @Test func aClickUnfoldsACaptionAndASecondClickFoldsIt() {
        var c = CaptionFold()
        #expect(c.open == nil, "every caption folded to begin with")
        c.clicked("valley")
        #expect(c.open == "valley")
        c.clicked("valley")
        #expect(c.open == nil, "a second click on it folds it back")
    }

    /// One caption open at a time: a click on another row's caption opens that one and folds the first.
    @Test func oneCaptionIsOpenAtATime() {
        var c = CaptionFold()
        c.clicked("valley")
        c.clicked("bonsai")
        #expect(c.open == "bonsai")
        c.clicked("valley")
        #expect(c.open == "valley")
    }

    /// Only the open row's height counts, never below the pitch; a fold, or another caption opening, forgets it.
    @Test func onlyTheOpenRowsHeightCountsAndAFoldForgetsIt() {
        var c = CaptionFold()
        c.measured("valley", height: 100, pitch: 59)
        #expect(c.extra == 0, "nothing open: nothing measured")
        c.clicked("valley")
        c.measured("bonsai", height: 100, pitch: 59)
        #expect(c.extra == 0, "another row's height is not the open row's")
        c.measured("valley", height: 89, pitch: 59)
        #expect(c.extra == 30)
        c.measured("valley", height: .nan, pitch: 59)
        #expect(c.extra == 30, "nonsense changes nothing")
        c.measured("valley", height: 40, pitch: 59)
        #expect(c.extra == 0, "never less than the pitch")
        c.measured("valley", height: 89, pitch: 59)
        c.clicked("bonsai")
        #expect(c.open == "bonsai" && c.extra == 0)
        c.measured("bonsai", height: 75, pitch: 59)
        c.clicked("bonsai")
        #expect(c.open == nil && c.extra == 0)
    }

    /// A row lifted by its handle folds its own open caption, so it travels at the list's pitch (what a lift's
    /// arithmetic reads); another row's open caption stays open.
    @Test func aLiftFoldsOnlyItsOwnRowsCaption() {
        var c = CaptionFold()
        c.clicked("valley")
        c.measured("valley", height: 89, pitch: 59)
        c.lifted("bonsai")
        #expect(c.open == "valley" && c.extra == 30)
        c.lifted("valley")
        #expect(c.open == nil && c.extra == 0)
    }
}

@Suite struct ListPitchTests {
    static let h = 59.0

    /// With no caption open the list as drawn is its pitch: every row one pitch tall, and the row under a point
    /// the pitch's own arithmetic — `BrowserRules.rowIndex`, `panelClick` and `scrollToShow` read it so, as
    /// before (their pins, BrowserRuleTests, unchanged).
    @Test func withNothingOpenTheListIsItsPitch() {
        let p = ListPitch(rowHeight: Self.h)
        for i in 0..<25 {
            #expect(p.top(ofRow: i) == Double(i) * Self.h && p.height(ofRow: i) == Self.h)
        }
        for scroll in [0.0, 33, 400] {
            for y in stride(from: 0.0, through: 1600, by: 7.5) {
                let at = Int(((y + scroll) / Self.h).rounded(.down))
                #expect(p.row(atY: y, scroll: scroll, count: 25) == (at < 25 ? at : nil), "y \(y), scrolled \(scroll)")
            }
        }
        #expect(ListPitch(rowHeight: Self.h, open: 3, extra: 0) == ListPitch(rowHeight: Self.h, open: 3))
        #expect(ListPitch(rowHeight: Self.h, open: 3, extra: 0).row(atY: 200, scroll: 0, count: 25) == 3)
    }

    /// An open caption's row is `extra` taller and the rows below it begin `extra` further down; a point anywhere
    /// on a row, the open one included, is that row. RED ON OLD (behavioural revert R6: the list read at its pitch
    /// alone, as before C2): a point on the open row's unfolded lines, and on the lower part of a row below it,
    /// is taken for the row after.
    @Test func anOpenCaptionsRowIsTallerAndEveryPointFindsItsOwnRow() {
        let p = ListPitch(rowHeight: Self.h, open: 2, extra: 30)
        #expect(p.top(ofRow: 1) == 59 && p.top(ofRow: 2) == 118 && p.height(ofRow: 2) == 89)
        #expect(p.top(ofRow: 3) == 207 && p.height(ofRow: 3) == 59 && p.top(ofRow: 5) == 325)
        for i in 0..<8 {
            let top = p.top(ofRow: i), bottom = top + p.height(ofRow: i)
            for y in stride(from: top, to: bottom, by: 0.5) {
                #expect(p.row(atY: y, scroll: 0, count: 8) == i, "y \(y) is on row \(i)")
            }
        }
        #expect(p.row(atY: 118 + 59 + 10, scroll: 0, count: 8) == 2, "the open row's unfolded lines")
        #expect(p.row(atY: 4 * Self.h + 30 + 50, scroll: 0, count: 8) == 4, "the lower part of a row below it")
        #expect(p.row(atY: 20, scroll: 300, count: 8) == 4, "scrolled: 320 down the list is on row 4 (266 … 325)")
        #expect(p.row(atY: p.top(ofRow: 7) + Self.h, scroll: 0, count: 8) == nil, "past the last row")
        #expect(p.row(atY: -1, scroll: 0, count: 8) == nil)
        #expect(ListPitch(rowHeight: Self.h, open: 1, extra: -5).extra == 0)
        #expect(ListPitch(rowHeight: Self.h, open: 1, extra: .nan).extra == 0)
    }

    /// The panel's right-click opens the menu of the row under the pointer, and a row moved by its menu or the
    /// keys is brought wholly into view, in the list as it is drawn. RED ON OLD (R6): the menu of the row after,
    /// and a scroll that leaves the moved row's foot out of view.
    @Test func aRightClickAndAMovedRowsScrollReadTheListAsDrawn() {
        let p = ListPitch(rowHeight: Self.h, open: 2, extra: 30)
        let list = CGRect(x: 8, y: 100, width: 680, height: 400)
        func click(_ y: Double) -> BrowserRules.PanelClick {
            BrowserRules.panelClick(rightButton: true, at: CGPoint(x: 300, y: 100 + y), onScenesTab: true, group: nil,
                                    listFrame: list, scroll: 0, pitch: p, count: 8)
        }
        #expect(click(4 * Self.h + 30 + 50) == .openRowMenu(4), "the lower part of row 4, below the open row")
        #expect(click(118 + 59 + 10) == .openRowMenu(2), "the open row's unfolded lines")
        #expect(click(30) == .openRowMenu(0))
        #expect(BrowserRules.panelClick(rightButton: false, at: CGPoint(x: 300, y: 300), onScenesTab: true, group: nil,
                                        listFrame: list, scroll: 0, pitch: p, count: 8) == .pass)
        #expect(BrowserRules.panelClick(rightButton: true, at: CGPoint(x: 300, y: 300), onScenesTab: true, group: .seasons,
                                        listFrame: list, scroll: 0, pitch: p, count: 8) == .swallow)
        // Row 7 is drawn 443 … 502: shown in a 400-point list from 102.
        #expect(BrowserRules.scrollToShow(row: 7, pitch: p, scroll: 0, viewport: 400, content: 2000) == 102)
        // The open row, 118 … 207: whole from 100 in a 150-point list; from 0 its foot is out, so 57.
        #expect(BrowserRules.scrollToShow(row: 2, pitch: p, scroll: 100, viewport: 150, content: 2000) == nil)
        #expect(BrowserRules.scrollToShow(row: 2, pitch: p, scroll: 0, viewport: 150, content: 2000) == 57)
    }
}

/// The caption's click does nothing else a click on the row does: the app's `CaptionClickView` takes the whole
/// press itself, as the handle does — its mouse-down, then its drags and its release read from the app's own
/// queue and dequeued, so none of them passes through the window to the row's tap that selects it — and the
/// release calls `captionClicked` alone, which changes the caption alone. A guard over the sources (the app
/// target is outside this test target, and AppKit hands no made-up press to a panel that is not on screen:
/// notes/vx-1152-plan.md, round 2's fixes); what the window server does with the press only the screen can
/// show. RED ON OLD (behavioural reverts R7: the view's mouse-down handed on to the row; and R8: the release
/// left to the window, as at the fourth live look's L4-1).
@Suite struct CaptionClickTests {
    static let app = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Ambient")

    /// The body of `func name…` in `text`, from its opening brace to the brace that closes it.
    static func body(of signature: String, in text: String) -> Substring? {
        guard let start = text.range(of: signature), let open = text.range(of: "{", range: start.upperBound..<text.endIndex)
        else { return nil }
        var depth = 0
        var i = open.lowerBound
        while i < text.endIndex {
            if text[i] == "{" { depth += 1 }
            if text[i] == "}" {
                depth -= 1
                if depth == 0 { return text[text.index(after: open.lowerBound)..<i] }
            }
            i = text.index(after: i)
        }
        return nil
    }

    /// L4-1: the press is followed to its release inside the mouse-down — the drags and the release read from
    /// the app's own queue and dequeued (keys left in it, so none is lost), the click made there, on a release
    /// over the caption. RED ON OLD (R8): the mouse-down reads nothing, and the release goes through the window.
    @Test func theCaptionFollowsItsOwnPressToItsRelease() throws {
        let view = try String(contentsOf: Self.app.appendingPathComponent("CaptionClick.swift"), encoding: .utf8)
        let down = try #require(Self.body(of: "override func mouseDown(with event: NSEvent)", in: view))
        #expect(down.contains("NSApp.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]"), "the drags and the release: \(down)")
        #expect(down.contains("inMode: .eventTracking, dequeue: true"), "read and taken off the queue: \(down)")
        #expect(!down.contains(".keyDown"), "a key waits in the queue for the release, never taken by the caption")
        #expect(down.contains("next.type == .leftMouseUp") && down.contains("model.captionClicked(name)"),
                "the release is the click: \(down)")
        #expect(down.contains("bounds.contains(convert(next.locationInWindow, from: nil))"), "only let go over the caption")
    }

    @Test func theCaptionsClickReachesNothingElse() throws {
        let view = try String(contentsOf: Self.app.appendingPathComponent("CaptionClick.swift"), encoding: .utf8)
        let down = try #require(Self.body(of: "override func mouseDown(with event: NSEvent)", in: view))
        let dragged = try #require(Self.body(of: "override func mouseDragged(with event: NSEvent)", in: view))
        let up = try #require(Self.body(of: "override func mouseUp(with event: NSEvent)", in: view))
        #expect(dragged.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "a drag that reaches it stops: \(dragged)")
        #expect(up.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "a release that reaches it stops: \(up)")
        let elsewhere = ["super.", "nextResponder", "select(", "onPlay", "toggleMenu", "openMenu", "onNext", "handle",
                         "press", "sendEvent"]
        for door in elsewhere {
            #expect(!up.contains(door) && !down.contains(door) && !dragged.contains(door), "the click reaches \(door)")
        }
        let model = try String(contentsOf: Self.app.appendingPathComponent("PanelModel.swift"), encoding: .utf8)
        let clicked = try #require(Self.body(of: "func captionClicked(_ name: String)", in: model))
        #expect(clicked.trimmingCharacters(in: .whitespacesAndNewlines) == "captions.clicked(name)",
                "a caption's click changes the caption alone: \(clicked)")
        let row = try String(contentsOf: Self.app.appendingPathComponent("SceneRow.swift"), encoding: .utf8)
        #expect(row.contains(".overlay { CaptionClick(model: model, name: name) }"), "the caption carries its own click")
    }
}
