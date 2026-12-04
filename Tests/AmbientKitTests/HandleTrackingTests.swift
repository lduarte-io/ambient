import Foundation
import Testing
@testable import AmbientKit

// VX-1042: Esc while a row is lifted puts it back. The rule (`HandlePress`) was right and pinned, but at two
// live looks the Esc never reached it: posted with the button held, it was lost inside the handle's SwiftUI
// drag gesture. The handle now follows its own press in AppKit and reads the drags, the release and the
// key-downs from the application's own queue (`HandleTracking`, and `RowHandleView` in the app). What the
// window server delivers while a button is held only the real screen can show (the six-step walk,
// `notes/vx-1035/fix-1-handoff.md`); these pin what the press does with what it reads.

/// The panel's model as the app forwards the handle's acts to it — `PanelModel.handleMoved`, `putBack`
/// (reached through `Panel.handled`, which asks `BrowserRules.panelKey` first), `handleReleased`, `select`,
/// and `Panel.sendEvent`'s `pressBegan` — cut to what decides a lift and a landing. Every decision here is
/// AmbientKit's; the stand-in only carries the acts to the rules, as the app's model does (the app target
/// is outside this test target).
private struct ModelStandIn {
    static let rowHeight = 50.0
    static let rows = 6
    /// The list's frame in the panel, top-left: six rows of 50 from y = 100.
    static let list = CGRect(x: 8, y: 100, width: 680, height: 300)

    var press = HandlePress()
    var lifts = 0
    var putBacks = 0
    var keysLogged: [UInt16] = []
    var landed: [(from: Int, to: Int)] = []
    var clicks = 0

    /// A mouse-down in the panel (`Panel.sendEvent`): a new press lets go of whatever Esc held.
    mutating func pressBegan() { if press.heldBack { press.began() } }

    /// One act of the handle's press on the row at `row`.
    mutating func apply(_ act: HandleTracking.Act, row: Int) {
        switch act {
        case .none:
            break
        case let .moved(travel, _):
            let fresh = press.lift == nil
                ? RowLift(name: "row\(row)", start: row, count: Self.rows, rowHeight: Self.rowHeight, scroll: 0)
                : nil
            if press.moved(travel: travel, lifting: fresh) { lifts += 1 }
        case let .released(pointer):
            if let move = press.released(insideList: Self.list.contains(pointer)) { landed.append(move) }
        case .clicked:
            clicks += 1
        case let .key(code):
            if HandleTracking.logsKey(during: press) { keysLogged.append(code) }
            switch BrowserRules.panelKey(KeyPress(keyCode: code), lifting: press.lift != nil, menuOpen: false,
                                         rowSelected: true, typing: false) {
            case .cancelLift: if press.escape() { putBacks += 1 }
            case .swallow, .closeMenu, .moveRow, .pass: break
            }
        }
    }
}

@Suite struct HandleTrackingTests {
    /// The second row's handle, in the panel: x inside the handle's column, y at the row's middle.
    static let handle = CGPoint(x: 27, y: 175)

    /// The six-step walk of `notes/vx-1035/fix-1-handoff.md`, as the handle's own press reads it: press
    /// the second row's handle and move down 60 points in 10-point steps — the row lifts; a raw Esc with
    /// the button still down — the row goes back and the key is logged; a further 30 points down with the
    /// button still down, then let go inside the list — nothing lifts and nothing lands (no ORDER). Then a
    /// fresh press on the same handle, 60 points, let go: it lifts and lands two places down.
    /// RED ON OLD (behavioural revert), through this stand-in's routing of the press's `.key` act to the
    /// rule: a press whose key-downs never reach the rule — what the looks saw — lands the row after the Esc.
    /// The app hands every key-down of the press on whatever the act says; that road is pinned by the source
    /// guard below (`HandleFollowsItsOwnPressTests`) and was proven on the real screen at the second live look.
    @Test func escapeWithTheButtonHeldPutsTheRowBackAndTheReleaseLandsNothing() {
        var model = ModelStandIn()
        let start = Self.handle

        // Steps 1 and 2: the press, 60 points down in 10-point steps, then Esc.
        model.pressBegan()
        var press = HandleTracking(pressedAt: start)
        for step in 1...6 {
            model.apply(press.dragged(to: CGPoint(x: start.x, y: start.y + Double(step) * 10)), row: 1)
        }
        #expect(model.lifts == 1 && model.press.lift?.name == "row1" && model.press.lift?.landing == 2)
        model.apply(press.keyDown(KeyRule.escape), row: 1)
        #expect(model.putBacks == 1, "the Esc reached the rule and put the row back")
        #expect(model.press.lift == nil && model.press.heldBack)
        #expect(model.keysLogged == [KeyRule.escape], "the key-down during the lifted press is logged with its code")

        // Step 3: a further 30 points down with the button still down, then let go inside the list.
        for step in 7...9 {
            model.apply(press.dragged(to: CGPoint(x: start.x, y: start.y + Double(step) * 10)), row: 1)
        }
        #expect(model.lifts == 1 && model.press.lift == nil, "nothing lifts after the Esc in the same press")
        let release = press.released(at: CGPoint(x: start.x, y: start.y + 90))
        #expect(release == .released(pointer: CGPoint(x: start.x, y: start.y + 90)))
        model.apply(release, row: 1)
        // Step 4: no landing (no ORDER), the row where it started.
        #expect(model.landed.isEmpty, "nothing lands after Esc: no ORDER")
        #expect(model.press.lift == nil)

        // Step 5: a fresh press lets the hold go; it lifts and lands.
        model.pressBegan()
        #expect(!model.press.heldBack)
        press = HandleTracking(pressedAt: start)
        for step in 1...6 {
            model.apply(press.dragged(to: CGPoint(x: start.x, y: start.y + Double(step) * 10)), row: 1)
        }
        model.apply(press.released(at: CGPoint(x: start.x, y: start.y + 60)), row: 1)
        #expect(model.lifts == 2 && model.landed.count == 1)
        #expect(model.landed.first?.from == 1 && model.landed.first?.to == 2)
        #expect(model.putBacks == 1 && model.keysLogged == [KeyRule.escape])
    }

    /// The press's own reading: a move under three points is still a click; from three points on (the old
    /// gesture's minimum distance, measured from the press in any direction) every move carries the
    /// handle's vertical travel since the press, down positive; let go after a drag is a release where the
    /// pointer is, without one a click; a key-down is handed on by its code.
    @Test func thePressReadsItsMovesItsReleaseAndItsKeys() {
        let start = CGPoint(x: 20, y: 200)
        var press = HandleTracking(pressedAt: start)
        #expect(press.dragged(to: CGPoint(x: 21, y: 202)) == .none)
        #expect(press.dragged(to: CGPoint(x: 22.9, y: 200)) == .none)
        #expect(!press.dragging)
        #expect(press.released(at: CGPoint(x: 21, y: 202)) == .clicked)
        #expect(press.keyDown(KeyRule.escape) == .key(code: KeyRule.escape))
        #expect(press.keyDown(KeyRule.space) == .key(code: KeyRule.space))
        // Sideways counts toward the threshold; the travel is vertical only.
        #expect(press.dragged(to: CGPoint(x: 23, y: 200)) == .moved(travel: 0, pointer: CGPoint(x: 23, y: 200)))
        #expect(press.dragging)
        // Once dragging, every move carries, back inside the threshold too, and upward is negative.
        #expect(press.dragged(to: CGPoint(x: 20, y: 201)) == .moved(travel: 1, pointer: CGPoint(x: 20, y: 201)))
        #expect(press.dragged(to: CGPoint(x: 20, y: 140)) == .moved(travel: -60, pointer: CGPoint(x: 20, y: 140)))
        #expect(press.released(at: CGPoint(x: 900, y: 40)) == .released(pointer: CGPoint(x: 900, y: 40)))
        // Nonsense is no move.
        var odd = HandleTracking(pressedAt: start)
        #expect(odd.dragged(to: CGPoint(x: 20, y: Double.nan)) == .none)
        #expect(odd.dragged(to: CGPoint(x: Double.infinity, y: 200)) == .none)
        #expect(!odd.dragging)
    }

    /// The log's key line is written for a key-down during a press that has lifted — a row lifted now, or
    /// put back by Esc earlier in the same press — and for no other: a press that never lifted, or one let
    /// go and a new one begun, logs nothing.
    @Test func aKeyIsLoggedOnlyDuringAPressThatHasLifted() {
        let row = RowLift(name: "row1", start: 1, count: 6, rowHeight: 50, scroll: 0)
        var p = HandlePress()
        p.began()
        #expect(!HandleTracking.logsKey(during: p))
        p.moved(travel: 10, lifting: row)
        #expect(HandleTracking.logsKey(during: p))
        p.escape()
        #expect(HandleTracking.logsKey(during: p), "after Esc, the same press")
        p.began()
        #expect(!HandleTracking.logsKey(during: p), "a new press")
        p.moved(travel: 10, lifting: row)
        _ = p.released(insideList: true)
        #expect(!HandleTracking.logsKey(during: p), "let go: the press is over")
    }
}

/// VX-1042's road, and rail 4: the handle follows its own press in AppKit — no SwiftUI drag gesture is
/// left in the app, and the handle's mouse-down reads the drags, the release and the key-downs from the
/// application's own queue and hands each key on to the panel's own key handling — while nothing in the
/// app taps, monitors, posts or reads the keyboard from the system. A guard over the sources, and the one
/// automated pin of the app's own key routing (the stand-in above routes the press's `.key` act itself).
/// RED ON OLD: the handle was a `DragGesture`, and no press read its own keys; and a `.keyDown` case that
/// reads the key and never hands it on.
@Suite struct HandleFollowsItsOwnPressTests {
    static let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources")

    static func swiftFiles(in folder: String) throws -> [(name: String, text: String)] {
        let dir = sources.appendingPathComponent(folder)
        guard let walk = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { return [] }
        return try walk.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
            .map { ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8)) }
    }

    @Test func theHandleReadsItsOwnPressKeysIncluded() throws {
        let app = try Self.swiftFiles(in: "Ambient")
        #expect(app.count >= 10, "the app's sources were not found under \(Self.sources.path)")
        for file in app {
            #expect(!file.text.contains("DragGesture"), "\(file.name) has a SwiftUI drag gesture")
        }
        let readers = app.filter { Self.handsItsKeysOn($0.text) }.map(\.name)
        #expect(readers == ["RowHandle.swift"], "the handle's press reads its key-downs and hands them on: \(readers)")
    }

    /// A handle's press loop reads key-downs from the app's own queue, and its `.keyDown` case — from its label
    /// to the next `case` or `default:` — hands the key on (`NSApp.sendEvent(next)`). Only that case's own body
    /// counts: another `sendEvent` of the loop (the panel-gone guard's, the default case's) is not the key's road,
    /// so a loop that reads its keys and never hands them on is caught (round 1's F2).
    static func handsItsKeysOn(_ text: String) -> Bool {
        let loop = #"override func mouseDown\(with event: NSEvent\)[\s\S]*?nextEvent\(matching: \[[^\]]*\.keyDown[^\]]*\]"#
        guard let reads = text.range(of: loop, options: .regularExpression),
              let label = text.range(of: "case .keyDown:", range: reads.upperBound..<text.endIndex) else { return false }
        let body = text[label.upperBound...]
        let end = body.range(of: #"\n\s*(case |default:)"#, options: .regularExpression)?.lowerBound ?? body.endIndex
        return body[..<end].contains("NSApp.sendEvent(next)")
    }

    @Test func nothingTapsMonitorsPostsOrReadsTheKeyboardFromTheSystem() throws {
        let all = try ["Ambient", "AmbientKit", "AmbientRender", "AmbientIcon"].flatMap(Self.swiftFiles(in:))
        #expect(all.count >= 40)
        let forbidden = #"addGlobalMonitorForEvents|addLocalMonitorForEvents|tapCreate|CGEventTap|CGEventPost|\.post\(tap:|keyState\(|CGEventSourceKeyState"#
        for file in all {
            let found = file.text.range(of: forbidden, options: .regularExpression)
            #expect(found == nil, "\(file.name): \(found.map { String(file.text[$0]) } ?? "")")
        }
    }
}
