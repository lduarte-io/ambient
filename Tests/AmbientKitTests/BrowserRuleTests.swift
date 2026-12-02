import Foundation
import Testing
@testable import AmbientKit

// The panel's Scenes tab, as pure rules (notes/vx-1035-plan.md §4.1; VX-1008): the rows and the group
// chips, a drag, Reset order, Play and Next, the two choices, the footer's line, and how the thumbnails
// are made. The SwiftUI face only calls these. Small test scenes with their own groups; never the registry.

private final class Spring: AmbientScene {
    static let name = "spring"; static let summary = "tests only"; static let group = SceneGroup.seasons
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
}
private final class Autumn: AmbientScene {
    static let name = "autumn"; static let summary = "tests only"; static let group = SceneGroup.seasons
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
}
private final class Tide: AmbientScene {
    static let name = "tide"; static let summary = "tests only"; static let group = SceneGroup.water
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
}
private final class Town: AmbientScene {
    static let name = "town"; static let summary = "tests only"; static let group = SceneGroup.places
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
}
private final class Ink: AmbientScene {      // 1-bit: black and white by default
    static let name = "ink"; static let summary = "tests only"
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
}
private final class Chalk: AmbientScene {
    static let name = "chalk"; static let summary = "tests only"
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
}

@Suite struct BrowserRuleTests {
    let catalog = SceneCatalog(types: [Ink.self, Tide.self, Spring.self, Chalk.self, Town.self, Autumn.self])
    static let defaultOrder = ["spring", "autumn", "tide", "town", "ink", "chalk"]

    /// The default layer: the grouped order, ten minutes, in order.
    var defaults: AmbientConfig {
        var c = AmbientConfig()
        c.order = Self.defaultOrder
        c.defaultOrder = Self.defaultOrder
        return c
    }

    // MARK: Rows

    @Test func allListsEverySceneInThePlayOrderAndAChipListsItsGroup() {
        var c = defaults
        c.set(SceneWeight(name: "tide", weight: 0)) // off: it keeps its row and its place
        #expect(BrowserRules.rows(c, group: nil, in: catalog) == Self.defaultOrder)
        #expect(BrowserRules.rows(c, group: .seasons, in: catalog) == ["spring", "autumn"])
        #expect(BrowserRules.rows(c, group: .water, in: catalog) == ["tide"])
        #expect(BrowserRules.rows(c, group: .places, in: catalog) == ["town"])
        #expect(BrowserRules.rows(c, group: .blackAndWhite, in: catalog) == ["ink", "chalk"])
        // Her order is the order every chip keeps.
        c.order = ["chalk", "town", "ink", "autumn", "tide", "spring"]
        #expect(BrowserRules.rows(c, group: .seasons, in: catalog) == ["autumn", "spring"])
        #expect(BrowserRules.rows(c, group: .blackAndWhite, in: catalog) == ["chalk", "ink"])
    }

    @Test func draggingOnlyUnderAll() {
        #expect(BrowserRules.canReorder(group: nil))
        for group in SceneGroup.allCases { #expect(!BrowserRules.canReorder(group: group)) }
    }

    // MARK: Her order

    @Test func aDragMovesTheRowsAsSwiftUIsOnMoveDoes() {
        let d = defaults
        // "autumn" (1) dropped before "ink" (4): it lands after "town".
        let down = BrowserRules.move(d, fromOffsets: [1], toOffset: 4, defaults: d, in: catalog)
        #expect(down.order == ["spring", "tide", "town", "autumn", "ink", "chalk"])
        // "chalk" (5) dropped before "spring" (0): first.
        let up = BrowserRules.move(d, fromOffsets: [5], toOffset: 0, defaults: d, in: catalog)
        #expect(up.order == ["chalk", "spring", "autumn", "tide", "town", "ink"])
        // To the very end.
        let end = BrowserRules.move(d, fromOffsets: [0], toOffset: 6, defaults: d, in: catalog)
        #expect(end.order == ["autumn", "tide", "town", "ink", "chalk", "spring"])
        // Several rows at once keep their own order.
        let two = BrowserRules.move(d, fromOffsets: [0, 2], toOffset: 5, defaults: d, in: catalog)
        #expect(two.order == ["autumn", "town", "ink", "spring", "tide", "chalk"])
        // The play order the Director reads is that order.
        #expect(down.playOrder(in: catalog) == down.order)
    }

    @Test func aDragThatChangesNothingOrIsOutOfRangeLeavesTheConfigAlone() {
        let d = defaults
        #expect(BrowserRules.move(d, fromOffsets: [2], toOffset: 2, defaults: d, in: catalog) == d)
        #expect(BrowserRules.move(d, fromOffsets: [2], toOffset: 3, defaults: d, in: catalog) == d)
        #expect(BrowserRules.move(d, fromOffsets: [9], toOffset: 0, defaults: d, in: catalog) == d)
        #expect(BrowserRules.move(d, fromOffsets: [], toOffset: 0, defaults: d, in: catalog) == d)
    }

    /// Her order is saved sparse: a drag writes `order`; dragging back to the default writes nothing.
    @Test func herOrderIsSavedSparseAndADragBackToTheDefaultSavesNothing() {
        let d = defaults
        let moved = BrowserRules.move(d, fromOffsets: [1], toOffset: 4, defaults: d, in: catalog)
        #expect(moved.layer(over: d).order == ["spring", "tide", "town", "autumn", "ink", "chalk"])
        // "autumn" (now 3) back before "tide" (1).
        let back = BrowserRules.move(moved, fromOffsets: [3], toOffset: 1, defaults: d, in: catalog)
        #expect(back.order == d.order)
        #expect(back.layer(over: d).order == nil)
        #expect(back.layer(over: d).isEmpty)
    }

    // MARK: Re-ordering by hand (V1-1: never the system drag)

    /// Half a row's travel moves the lifted row one place, a row and a half two; it never leaves the list,
    /// and nonsense keeps it where it was.
    @Test func whereALiftedRowLands() {
        let h = 50.0
        #expect(BrowserRules.landingIndex(from: 2, travel: 0, rowHeight: h, count: 6) == 2)
        #expect(BrowserRules.landingIndex(from: 2, travel: 24.9, rowHeight: h, count: 6) == 2)
        #expect(BrowserRules.landingIndex(from: 2, travel: 25, rowHeight: h, count: 6) == 3)
        #expect(BrowserRules.landingIndex(from: 2, travel: 74.9, rowHeight: h, count: 6) == 3)
        #expect(BrowserRules.landingIndex(from: 2, travel: 75, rowHeight: h, count: 6) == 4)
        #expect(BrowserRules.landingIndex(from: 2, travel: -25, rowHeight: h, count: 6) == 1)
        #expect(BrowserRules.landingIndex(from: 2, travel: -24.9, rowHeight: h, count: 6) == 2)
        #expect(BrowserRules.landingIndex(from: 2, travel: -1000, rowHeight: h, count: 6) == 0)
        #expect(BrowserRules.landingIndex(from: 2, travel: 1e300, rowHeight: h, count: 6) == 5)
        #expect(BrowserRules.landingIndex(from: 2, travel: -.infinity, rowHeight: h, count: 6) == 2)
        #expect(BrowserRules.landingIndex(from: 2, travel: .nan, rowHeight: h, count: 6) == 2)
        #expect(BrowserRules.landingIndex(from: 2, travel: 100, rowHeight: 0, count: 6) == 2)
        #expect(BrowserRules.landingIndex(from: 9, travel: 0, rowHeight: h, count: 6) == 5)
        #expect(BrowserRules.landingIndex(from: 0, travel: 100, rowHeight: h, count: 0) == 0)
    }

    /// The other rows open the gap where it would land: lifted down, the rows it passes step up one;
    /// lifted up, they step down one; the rest stay.
    @Test func theOtherRowsOpenTheGap() {
        // Row 1 of 6 held over row 3.
        #expect((0..<6).map { BrowserRules.gapShift(row: $0, lifted: 1, landing: 3) } == [0, 0, -1, -1, 0, 0])
        // Row 4 held over row 1.
        #expect((0..<6).map { BrowserRules.gapShift(row: $0, lifted: 4, landing: 1) } == [0, 1, 1, 1, 0, 0])
        #expect((0..<6).map { BrowserRules.gapShift(row: $0, lifted: 2, landing: 2) } == [0, 0, 0, 0, 0, 0])
    }

    /// The drop: the row lands where `landingIndex` said, through the drop rule there always was, so her
    /// order is saved sparse exactly as before — and a row put back where it came from writes nothing.
    @Test func aRowDroppedWhereItLandsIsHerOrder() {
        let d = defaults
        let down = BrowserRules.moveRow(d, from: 1, to: 3, defaults: d, in: catalog)
        #expect(down.order == ["spring", "tide", "town", "autumn", "ink", "chalk"])
        #expect(down == BrowserRules.move(d, fromOffsets: [1], toOffset: 4, defaults: d, in: catalog))
        let up = BrowserRules.moveRow(d, from: 5, to: 0, defaults: d, in: catalog)
        #expect(up.order == ["chalk", "spring", "autumn", "tide", "town", "ink"])
        let last = BrowserRules.moveRow(d, from: 0, to: 5, defaults: d, in: catalog)
        #expect(last.order == ["autumn", "tide", "town", "ink", "chalk", "spring"])
        #expect(BrowserRules.moveRow(d, from: 2, to: 2, defaults: d, in: catalog) == d)
        #expect(down.layer(over: d).order == down.order)
        let back = BrowserRules.moveRow(down, from: 3, to: 1, defaults: d, in: catalog)
        #expect(back.order == d.order && back.layer(over: d).isEmpty)
    }

    /// The whole gesture as she makes it: press the handle of the second row, move down a row and a half,
    /// the list scrolls a row under it, let go inside the list — it lands four places down. Let go outside
    /// the list, it goes back.
    @Test func aLiftFollowsThePointerAndTheScrolling() throws {
        var lift = RowLift(name: "autumn", start: 1, count: 6, rowHeight: 50, scroll: 20)
        #expect(lift.landing == 1 && lift.travel == 0)
        #expect((0..<6).map(lift.offset(ofRow:)) == [0, 0, 0, 0, 0, 0])
        lift.pointerTravel = 75
        #expect(lift.landing == 3)
        #expect((0..<6).map(lift.offset(ofRow:)) == [0, 75, -50, -50, 0, 0])
        lift.scroll = 70 // the list scrolled a row while she held it near the bottom
        #expect(lift.travel == 125 && lift.landing == 4)
        #expect((0..<6).map(lift.offset(ofRow:)) == [0, 125, -50, -50, -50, 0])
        #expect(lift.drop(insideList: false) == nil)
        let to = try #require(lift.drop(insideList: true))
        #expect(to == 4)
        #expect(BrowserRules.moveRow(defaults, from: lift.start, to: to, defaults: defaults, in: catalog).order
                == ["spring", "tide", "town", "ink", "autumn", "chalk"])
        // Back up past the top: the first place, and the rows above it step down.
        lift.pointerTravel = -400
        #expect(lift.landing == 0)
        #expect((0..<6).map(lift.offset(ofRow:)) == [50, -400 + 50, 0, 0, 0, 0])
    }

    /// VX-1042: Esc while a row is lifted puts it back and holds the rest of THAT press — the release after
    /// it changes nothing (no ORDER), even when the gesture behind the press ends and begins again (what
    /// the second live look's step D met: the panel stayed open, right, but the release still dropped the
    /// row). Only a new press lets the hold go. A gesture the system cancels, with no Esc, puts the row
    /// back and holds nothing.
    @Test func escapeDuringALiftPutsItBackAndHoldsTheRestOfThatPress() {
        func row() -> RowLift { RowLift(name: "autumn", start: 1, count: 6, rowHeight: 50, scroll: 0) }
        var p = HandlePress()
        p.began()
        let first = p.moved(travel: 4, lifting: row())
        let carried = p.moved(travel: 60, lifting: row())
        #expect(first && !carried && p.lift?.landing == 2)
        let escaped = p.escape()
        #expect(escaped && p.lift == nil && p.heldBack)
        // The gesture ends, begins again inside the same press, moves on and is let go inside the list.
        let gone = p.gestureGone()
        let relifted = p.moved(travel: 64, lifting: row())
        #expect(!gone && !relifted && p.lift == nil)
        let dropped = p.released(insideList: true)
        #expect(dropped == nil, "nothing lands after Esc: no ORDER")
        // Still held after that release: a stray move before the next press lifts nothing.
        let stray = p.moved(travel: 70, lifting: row())
        #expect(!stray && p.lift == nil)
        // A new press lifts again, and its release lands.
        p.began()
        let again = p.moved(travel: 5, lifting: row())
        _ = p.moved(travel: 60, lifting: row())
        let landed = p.released(insideList: true)
        #expect(again && landed?.from == 1 && landed?.to == 2 && p.lift == nil && !p.heldBack)
        // Esc with nothing lifted holds nothing.
        p.began()
        let idle = p.escape()
        #expect(!idle && !p.heldBack)
        // A gesture the system cancels, with no Esc: the row goes back and the press is not held.
        _ = p.moved(travel: 40, lifting: row())
        let cancelled = p.gestureGone()
        let next = p.moved(travel: 45, lifting: row())
        #expect(cancelled && !p.heldBack && next && p.lift != nil)
        // Let go outside the list, or back where it started: nothing moves.
        let outside = p.released(insideList: false)
        #expect(outside == nil && p.lift == nil)
        _ = p.moved(travel: 10, lifting: row())
        let home = p.released(insideList: true)
        #expect(home == nil)
        // The list scrolling under a lift carries it.
        _ = p.moved(travel: 0, lifting: row())
        p.scrolled(to: 100)
        #expect(p.lift?.landing == 3)
    }

    /// The row menu (and ⌥↑ ⌥↓): each move, and the ones that cannot apply greyed.
    @Test func theRowMenusFourMoves() {
        #expect(BrowserRules.RowMove.allCases.map(\.title) == ["Move to top", "Move up", "Move down", "Move to bottom"])
        #expect(BrowserRules.target(.toTop, index: 3, count: 6) == 0)
        #expect(BrowserRules.target(.up, index: 3, count: 6) == 2)
        #expect(BrowserRules.target(.down, index: 3, count: 6) == 4)
        #expect(BrowserRules.target(.toBottom, index: 3, count: 6) == 5)
        for move in [BrowserRules.RowMove.toTop, .up] { #expect(BrowserRules.target(move, index: 0, count: 6) == nil) }
        for move in [BrowserRules.RowMove.down, .toBottom] { #expect(BrowserRules.target(move, index: 5, count: 6) == nil) }
        for move in BrowserRules.RowMove.allCases {
            #expect(BrowserRules.target(move, index: 0, count: 1) == nil)
            #expect(BrowserRules.target(move, index: 6, count: 6) == nil)
            #expect(BrowserRules.target(move, index: -1, count: 6) == nil)
        }
        let d = defaults
        #expect(BrowserRules.moveRow(d, named: "town", .toTop, defaults: d, in: catalog).order == ["town", "spring", "autumn", "tide", "ink", "chalk"])
        #expect(BrowserRules.moveRow(d, named: "town", .up, defaults: d, in: catalog).order == ["spring", "autumn", "town", "tide", "ink", "chalk"])
        #expect(BrowserRules.moveRow(d, named: "town", .down, defaults: d, in: catalog).order == ["spring", "autumn", "tide", "ink", "town", "chalk"])
        #expect(BrowserRules.moveRow(d, named: "town", .toBottom, defaults: d, in: catalog).order == ["spring", "autumn", "tide", "ink", "chalk", "town"])
        #expect(BrowserRules.moveRow(d, named: "spring", .up, defaults: d, in: catalog) == d)
        #expect(BrowserRules.moveRow(d, named: "nope", .down, defaults: d, in: catalog) == d)
        // Down then up again: back to the default, nothing of hers to save.
        let there = BrowserRules.moveRow(d, named: "tide", .down, defaults: d, in: catalog)
        #expect(BrowserRules.moveRow(there, named: "tide", .up, defaults: d, in: catalog).layer(over: d).isEmpty)
    }

    /// The panel's own keys, before KeyRule.pane: a lift waits for its drop (Esc puts it back), an open
    /// menu takes Esc, ⌥↑ ⌥↓ move the selected row unless a field is being typed in.
    @Test func thePanelsKeysAroundALiftAMenuAndTheSelectedRow() {
        func key(_ code: UInt16, option: Bool = false, command: Bool = false, control: Bool = false, held: Bool = false) -> KeyPress {
            KeyPress(keyCode: code, command: command, control: control, option: option, isRepeat: held)
        }
        let esc = key(KeyRule.escape)
        let optUp = key(KeyRule.upArrow, option: true), optDown = key(KeyRule.downArrow, option: true)
        #expect(BrowserRules.panelKey(esc, lifting: true, menuOpen: false, rowSelected: true, typing: false) == .cancelLift)
        #expect(BrowserRules.panelKey(key(KeyRule.escape, held: true), lifting: true, menuOpen: false, rowSelected: true, typing: false) == .swallow)
        #expect(BrowserRules.panelKey(optDown, lifting: true, menuOpen: false, rowSelected: true, typing: false) == .swallow)
        #expect(BrowserRules.panelKey(key(13, command: true), lifting: true, menuOpen: true, rowSelected: true, typing: false) == .swallow) // ⌘W waits
        #expect(BrowserRules.panelKey(esc, lifting: false, menuOpen: true, rowSelected: true, typing: false) == .closeMenu)
        #expect(BrowserRules.panelKey(key(KeyRule.escape, held: true), lifting: false, menuOpen: true, rowSelected: true, typing: false) == .swallow)
        #expect(BrowserRules.panelKey(esc, lifting: false, menuOpen: false, rowSelected: true, typing: false) == .pass) // KeyRule.pane closes the panel
        #expect(BrowserRules.panelKey(optUp, lifting: false, menuOpen: false, rowSelected: true, typing: false) == .moveRow(.up))
        #expect(BrowserRules.panelKey(optDown, lifting: false, menuOpen: true, rowSelected: true, typing: false) == .moveRow(.down))
        #expect(BrowserRules.panelKey(key(KeyRule.downArrow, option: true, held: true), lifting: false, menuOpen: false, rowSelected: true, typing: false) == .moveRow(.down))
        #expect(BrowserRules.panelKey(optUp, lifting: false, menuOpen: false, rowSelected: false, typing: false) == .pass)
        #expect(BrowserRules.panelKey(optUp, lifting: false, menuOpen: false, rowSelected: true, typing: true) == .pass)
        #expect(BrowserRules.panelKey(key(KeyRule.upArrow), lifting: false, menuOpen: false, rowSelected: true, typing: false) == .pass)
        #expect(BrowserRules.panelKey(key(KeyRule.upArrow, option: true, command: true), lifting: false, menuOpen: false, rowSelected: true, typing: false) == .pass)
        #expect(BrowserRules.panelKey(key(KeyRule.upArrow, option: true, control: true), lifting: false, menuOpen: false, rowSelected: true, typing: false) == .pass)
        #expect(BrowserRules.panelKey(key(KeyRule.leftArrow, option: true), lifting: false, menuOpen: false, rowSelected: true, typing: false) == .pass)
    }

    /// Held near the list's top or bottom edge, the lifted row scrolls the list, faster nearer the edge
    /// and past it; never beyond the content; a moved row is brought into view.
    @Test func theListScrollsUnderALiftedRowNearItsEdges() {
        let top = 100.0, bottom = 500.0, e = BrowserRules.autoScrollEdge, fast = BrowserRules.autoScrollFastest
        #expect(BrowserRules.autoScroll(pointerY: 300, top: top, bottom: bottom) == 0)
        #expect(BrowserRules.autoScroll(pointerY: top + e, top: top, bottom: bottom) == 0)
        #expect(BrowserRules.autoScroll(pointerY: top + e / 2, top: top, bottom: bottom) == -fast / 2)
        #expect(BrowserRules.autoScroll(pointerY: top, top: top, bottom: bottom) == -fast)
        #expect(BrowserRules.autoScroll(pointerY: top - 300, top: top, bottom: bottom) == -fast)
        #expect(BrowserRules.autoScroll(pointerY: bottom - e / 2, top: top, bottom: bottom) == fast / 2)
        #expect(BrowserRules.autoScroll(pointerY: bottom + 50, top: top, bottom: bottom) == fast)
        #expect(BrowserRules.autoScroll(pointerY: .nan, top: top, bottom: bottom) == 0)
        #expect(BrowserRules.autoScroll(pointerY: 120, top: 100, bottom: 100) == 0)
        #expect(BrowserRules.clampedScroll(-5, content: 1200, viewport: 400) == 0)
        #expect(BrowserRules.clampedScroll(900, content: 1200, viewport: 400) == 800)
        #expect(BrowserRules.clampedScroll(300, content: 1200, viewport: 400) == 300)
        #expect(BrowserRules.clampedScroll(300, content: 200, viewport: 400) == 0)
        #expect(BrowserRules.clampedScroll(.nan, content: 1200, viewport: 400) == 0)
        // Rows of 50 in a 400-point view over 24 rows (1200 points), scrolled to 100: rows 2…9 show.
        #expect(BrowserRules.scrollToShow(row: 4, rowHeight: 50, scroll: 100, viewport: 400, content: 1200) == nil)
        #expect(BrowserRules.scrollToShow(row: 1, rowHeight: 50, scroll: 100, viewport: 400, content: 1200) == 50)
        #expect(BrowserRules.scrollToShow(row: 0, rowHeight: 50, scroll: 100, viewport: 400, content: 1200) == 0)
        #expect(BrowserRules.scrollToShow(row: 10, rowHeight: 50, scroll: 100, viewport: 400, content: 1200) == 150)
        #expect(BrowserRules.scrollToShow(row: 23, rowHeight: 50, scroll: 100, viewport: 400, content: 1200) == 800)
    }

    /// A right-click on a row opens that row's menu: the row under the point, the scroll counted.
    @Test func theRowUnderAPoint() {
        #expect(BrowserRules.rowIndex(atY: 0, scroll: 0, rowHeight: 50, count: 6) == 0)
        #expect(BrowserRules.rowIndex(atY: 49.9, scroll: 0, rowHeight: 50, count: 6) == 0)
        #expect(BrowserRules.rowIndex(atY: 50, scroll: 0, rowHeight: 50, count: 6) == 1)
        #expect(BrowserRules.rowIndex(atY: 10, scroll: 120, rowHeight: 50, count: 6) == 2)
        #expect(BrowserRules.rowIndex(atY: 299, scroll: 0, rowHeight: 50, count: 6) == 5)
        #expect(BrowserRules.rowIndex(atY: 300, scroll: 0, rowHeight: 50, count: 6) == nil)
        #expect(BrowserRules.rowIndex(atY: -1, scroll: 0, rowHeight: 50, count: 6) == nil)
        #expect(BrowserRules.rowIndex(atY: .nan, scroll: 0, rowHeight: 50, count: 6) == nil)
        #expect(BrowserRules.rowIndex(atY: 10, scroll: 0, rowHeight: 0, count: 6) == nil)
    }

    /// Ladder round 1, m2: off the Scenes tab, or off a row, every right-click is swallowed — AppKit never
    /// hears it, so no system context menu (a text field's) opens beneath the show, and the list's frame
    /// of a moment ago opens no row menu no one can see on another tab. Only a right-click on a row of the
    /// Scenes tab under All opens that row's menu; the left button is the panel's own.
    @Test func aRightClickOpensARowsMenuOnlyOnARowAndIsSwallowedEverywhereElse() {
        let list = CGRect(x: 8, y: 100, width: 680, height: 300) // six rows of 50 fill it
        func click(_ x: Double, _ y: Double, right: Bool = true, scenes: Bool = true, group: SceneGroup? = nil,
                   frame: CGRect = list, scroll: Double = 0) -> BrowserRules.PanelClick {
            BrowserRules.panelClick(rightButton: right, at: CGPoint(x: x, y: y), onScenesTab: scenes, group: group,
                                    listFrame: frame, scroll: scroll, rowHeight: 50, count: 6)
        }
        // On a row of the Scenes tab under All: its menu, the scroll counted.
        #expect(click(300, 100) == .openRowMenu(0))
        #expect(click(300, 260) == .openRowMenu(3))
        #expect(click(300, 110, scroll: 120) == .openRowMenu(2))
        // Off a row: in the list past its last row, above it (the chips), below it (the footer), beside it.
        #expect(click(300, 450, frame: CGRect(x: 8, y: 100, width: 680, height: 400)) == .swallow) // rows end at 400
        #expect(click(300, 60) == .swallow)
        #expect(click(300, 450) == .swallow)
        #expect(click(2, 200) == .swallow)
        // Under a group chip there is no row menu: swallowed, on a row too.
        #expect(click(300, 200, group: .water) == .swallow)
        // On the Settings or Clips tab — the old list's frame still set, or cleared — swallowed.
        #expect(click(300, 200, scenes: false) == .swallow)
        #expect(click(300, 200, scenes: false, frame: .zero) == .swallow)
        // The Scenes tab before its list is measured: swallowed.
        #expect(click(300, 200, frame: .zero) == .swallow)
        // The left button is the panel's own, everywhere.
        #expect(click(300, 200, right: false) == .pass)
        #expect(click(300, 200, right: false, scenes: false) == .pass)
        #expect(click(300, 450, right: false) == .pass)
    }

    /// The row menu's card opens below its row, or above it when the list ends first, inside the list.
    @Test func theMenuOpensBelowItsRowOrAbove() {
        #expect(BrowserRules.menuTop(rowTop: 100, rowHeight: 50, menuHeight: 120, listHeight: 480) == 146)
        #expect(BrowserRules.menuTop(rowTop: 400, rowHeight: 50, menuHeight: 120, listHeight: 480) == 284)
        #expect(BrowserRules.menuTop(rowTop: -30, rowHeight: 50, menuHeight: 120, listHeight: 480) == 16)
        #expect(BrowserRules.menuTop(rowTop: 40, rowHeight: 50, menuHeight: 120, listHeight: 150) == 4) // a list too short for it: at its top
    }

    @Test func resetOrderReturnsToTheDefaultGroupedOrder() {
        let d = defaults
        let moved = BrowserRules.move(d, fromOffsets: [5], toOffset: 0, defaults: d, in: catalog)
        #expect(BrowserRules.hasOwnOrder(moved, defaults: d))
        let reset = BrowserRules.resetOrder(moved, defaults: d)
        #expect(reset.order == Self.defaultOrder)
        #expect(!BrowserRules.hasOwnOrder(reset, defaults: d))
        #expect(reset.layer(over: d).isEmpty)
        #expect(!BrowserRules.hasOwnOrder(d, defaults: d))
    }

    // MARK: Play and Next

    @Test func nextQueuesAndPressedAgainTakesItOut() {
        let dir = Director(size: small, config: lettersConfig(), seed: 3, catalog: letters)
        #expect(BrowserRules.pressNext("d", on: dir) == .enqueue)
        #expect(BrowserRules.pressNext("b", on: dir) == .enqueue)
        #expect(dir.queue == ["d", "b"])
        #expect(BrowserRules.queuePlace("d", queue: dir.queue) == 1)
        #expect(BrowserRules.queuePlace("b", queue: dir.queue) == 2)
        #expect(BrowserRules.queuePlace("c", queue: dir.queue) == nil)
        #expect(dir.upNext == "d")
        #expect(BrowserRules.pressNext("d", on: dir) == .dequeue)
        #expect(dir.queue == ["b"])
        #expect(BrowserRules.queuePlace("b", queue: dir.queue) == 1)
        #expect(BrowserRules.nextPress("b", queue: dir.queue) == .dequeue)
        #expect(BrowserRules.nextPress("e", queue: dir.queue) == .enqueue)
    }

    /// Play is `go(to:)`: the scene she pressed is "now" at once (marked while it dissolves in), the
    /// order goes on from it, and a queued scene still comes first.
    @Test func playMarksTheSceneAtOnceAndTheOrderGoesOnFromIt() {
        let dir = Director(size: small, config: lettersConfig(), seed: 3, catalog: letters)
        #expect(BrowserRules.now(of: dir) == .init(now: "a", upNext: "b", queue: []))
        dir.go(to: "c")
        #expect(BrowserRules.now(of: dir).now == "c")
        #expect(BrowserRules.now(of: dir).upNext == "d")
        land(dir)
        _ = BrowserRules.pressNext("a", on: dir)
        #expect(BrowserRules.now(of: dir) == .init(now: "c", upNext: "a", queue: ["a"]))
        dir.next()
        land(dir)
        #expect(BrowserRules.now(of: dir) == .init(now: "a", upNext: "d", queue: []))
    }

    // MARK: The two choices

    /// A1-1: "stay until Space" is `advance = false` and touches no minutes; "go to the next" is
    /// `advance = true`, every minute as it was. Only a config where going on would still move nothing —
    /// her `{ "rotateMinutes": 0 }`, from before `advance` — gets usual minutes back: her last, else the
    /// default file's (so nothing new is written), else ten. (Changed with A1-1: staying used to write
    /// `rotateMinutes = 0`, which left a scene with its own minutes moving on.)
    @Test func whenAScenesMinutesAreUp() {
        let d = defaults
        #expect(BrowserRules.movesOn(d, in: catalog))
        // Staying: advance off, the usual minutes and every scene's own left as they are.
        var custom = d
        custom.rotateMinutes = 4
        custom.set(SceneWeight(name: "tide", weight: 1, minutes: 2))
        let stay = BrowserRules.setMovesOn(false, custom, defaults: d, last: nil, in: catalog)
        #expect(!stay.advance && stay.rotateMinutes == 4 && stay.minutes(for: "tide") == 2)
        #expect(!BrowserRules.movesOn(stay, in: catalog))
        #expect(stay.layer(over: d).advance == false)
        // Going on: exactly the config there was before.
        #expect(BrowserRules.setMovesOn(true, stay, defaults: d, last: 9, in: catalog) == custom)
        #expect(BrowserRules.setMovesOn(true, custom, defaults: d, last: 9, in: catalog) == custom) // already goes on
        // Her file from before `advance`: the usual minutes 0, nothing of its own — it stays, and says so.
        var hers = d
        hers.rotateMinutes = 0
        #expect(hers.advance && !BrowserRules.movesOn(hers, in: catalog))
        let on = BrowserRules.setMovesOn(true, hers, defaults: d, last: nil, in: catalog)
        #expect(on.advance && on.rotateMinutes == 10)
        #expect(on.layer(over: d).rotateMinutes == nil && on.layer(over: d).isEmpty)
        #expect(BrowserRules.setMovesOn(true, hers, defaults: d, last: 7, in: catalog).rotateMinutes == 7)
        var noDefault = d
        noDefault.rotateMinutes = 0
        #expect(BrowserRules.setMovesOn(true, hers, defaults: noDefault, last: nil, in: catalog).rotateMinutes == BrowserRules.fallbackMinutes)
        // The usual minutes at 0 but a scene with its own: that scene moves on, so it reads "go to the
        // next", and going on changes nothing.
        var ownOnly = hers
        ownOnly.set(SceneWeight(name: "town", weight: 1, minutes: 3))
        #expect(BrowserRules.movesOn(ownOnly, in: catalog))
        #expect(BrowserRules.setMovesOn(true, ownOnly, defaults: d, last: nil, in: catalog) == ownOnly)
        // …unless that scene is off: then nothing she plays moves on.
        ownOnly.set(SceneWeight(name: "town", weight: 0, minutes: 3))
        #expect(!BrowserRules.movesOn(ownOnly, in: catalog))
        #expect(BrowserRules.minutesToRemember(custom) == 4)
        #expect(BrowserRules.minutesToRemember(hers) == nil)
    }

    @Test func inThisOrderOrShuffled() {
        let d = defaults
        let shuffled = BrowserRules.setShuffled(true, d)
        #expect(shuffled.shuffle)
        #expect(shuffled.layer(over: d).shuffle == true)
        let back = BrowserRules.setShuffled(false, shuffled)
        #expect(!back.shuffle)
        #expect(back.layer(over: d).isEmpty)
    }

    // MARK: The registry's words

    @Test func titlesAndGroupsComeFromTheScenesTypes() {
        #expect(BrowserRules.title("koi-ripple") == KoiRipplePond.title)
        #expect(BrowserRules.group("koi") == .blackAndWhite)
        #expect(BrowserRules.group("valley") == .seasons)
        #expect(BrowserRules.title("no-such-scene") == "no-such-scene")
        #expect(BrowserRules.group("no-such-scene") == nil)
    }

    // MARK: Thumbnails

    /// Made at the picture the pane's largest pixel size gives — a size every scene is tested at — and
    /// shown at a whole-number fraction of the screen's pixels, never wider than about 110 points.
    @Test func thumbnailsAreMadeAtATestedSizeAndShownWhole() {
        let pro = ThumbnailPlan.size(screenWidth: 1728, screenHeight: 1117)
        let air = ThumbnailPlan.size(screenWidth: 1470, screenHeight: 956)
        #expect(pro == PixelSize(width: 288, height: 187))
        #expect(air == PixelSize(width: 245, height: 160))
        #expect(SceneSizeTests.paneSizes.contains(pro) && SceneSizeTests.paneSizes.contains(air))
        // On a Retina screen, half the scene's pixels each way: 72 points across for the Pro.
        #expect(ThumbnailPlan.divisor(pixelsWide: 288, backingScale: 2) == 2)
        #expect(ThumbnailPlan.displaySize(pro, backingScale: 2) == (72, 46.75))
        // On a 1× screen, a third: 96 points.
        #expect(ThumbnailPlan.divisor(pixelsWide: 288, backingScale: 1) == 3)
        #expect(ThumbnailPlan.displaySize(pro, backingScale: 1).width == 96)
        for (px, scale) in [(288, 2.0), (245, 2.0), (288, 1.0), (864, 2.0), (1, 2.0), (288, 0), (288, .nan)] {
            let w = ThumbnailPlan.displaySize(PixelSize(width: px, height: 10), backingScale: scale).width
            #expect(w <= ThumbnailPlan.widestPoints && w > 0, "\(px) at \(scale)")
        }
    }

    /// Every row is one pitch tall — the thumbnail and a little room — so where a lifted row lands is
    /// arithmetic: 59 points on the Pro, 52 on the Air, 75 on a 1× screen.
    @Test func everyRowIsOnePitch() {
        let pro = ThumbnailPlan.size(screenWidth: 1728, screenHeight: 1117)
        let air = ThumbnailPlan.size(screenWidth: 1470, screenHeight: 956)
        #expect(ThumbnailPlan.rowHeight(pro, backingScale: 2) == 59)
        #expect(ThumbnailPlan.rowHeight(air, backingScale: 2) == 52)
        #expect(ThumbnailPlan.rowHeight(pro, backingScale: 1) == 75)
        #expect(ThumbnailPlan.rowHeight(PixelSize(width: 10, height: 2), backingScale: 2) == ThumbnailPlan.shortestRow)
    }
}

/// The live look's V1-1 (and V1-2): a system drag from the panel drew its image in a window at layer 500,
/// beneath the show (1000) and the panel (1001), so nothing was seen moving and the drop did nothing; a
/// system menu or popover opens in a window of its own at a level below the show too (a menu at 101). So
/// nothing in the app may start one: the rows are re-ordered inside the panel (RowLift, the row's own
/// menu, ⌥↑ ⌥↓). A guard over the app's sources. RED ON OLD: the Scenes list used `.onMove(`.
@Suite struct NoSystemWindowsOverTheShowTests {
    static let appSources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Ambient")

    static let forbidden: [(what: String, pattern: String)] = [
        ("a List's drag to re-order", #"\.onMove\s*\("#),
        ("a drag source", #"\.onDrag\s*\(|\.draggable\s*\(|beginDraggingSession\s*\(|NSDraggingSource"#),
        ("a drop target", #"\.onDrop\s*\(|\.dropDestination\s*\("#),
        ("a system context menu", #"\.contextMenu\s*[({]"#),
        ("a pop-up or pull-down menu", #"\bMenu\s*[({]|\.pickerStyle\(\s*\.menu\s*\)|NSPopUpButton|popUpContextMenu|popUp\(positioning"#),
        ("a popover", #"\.popover\s*\(|NSPopover"#),
        // X2b: a clip is saved without asking where (~/Movies/Ambient) — a file panel opens a window of
        // its own beneath the show too.
        ("a system file panel", #"NSSavePanel|NSOpenPanel|\.fileExporter\s*\(|\.fileImporter\s*\(|\.fileMover\s*\("#),
    ]

    @Test func nothingInTheAppStartsASystemDragOrOpensASystemMenu() throws {
        let files = try FileManager.default.contentsOfDirectory(at: Self.appSources, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        #expect(files.count >= 10, "the app's sources were not found at \(Self.appSources.path)")
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for (what, pattern) in Self.forbidden {
                let found = text.range(of: pattern, options: .regularExpression)
                #expect(found == nil, "\(file.lastPathComponent) has \(what): \(found.map { String(text[$0]) } ?? "")")
            }
        }
    }

    /// Ladder round 1, m2, the field editor's half: the panel's text fields edit through its own field
    /// editor, which answers no context menu (AppKit's Cut, Copy, Paste and Spelling menu is a system
    /// menu, drawn beneath the show) and drags no selection; and the app makes no other text view whose
    /// menu would be AppKit's. (The right-click routing is the pure rule, `BrowserRules.panelClick`.)
    @Test func thePanelsFieldEditorOpensNoMenuAndDragsNothing() throws {
        let panel = try String(contentsOf: Self.appSources.appendingPathComponent("Panel.swift"), encoding: .utf8)
        let editor = #"final class PanelFieldEditor: NSTextView \{[\s\S]*?"#
        for (what, pattern) in [
            ("hands its field editor to every text field it edits", #"windowWillReturnFieldEditor[\s\S]*?client is NSTextField \? fieldEditor"#),
            ("its field editor answers no context menu", editor + #"override func menu\(for event: NSEvent\) -> NSMenu\? \{ nil \}"#),
            ("its field editor has no default menu", editor + #"override class var defaultMenu: NSMenu\? \{ nil \}"#),
            ("its field editor drags no selection", editor + #"override func dragSelection\([^)]*\) -> Bool \{ false \}"#),
        ] {
            #expect(panel.range(of: pattern, options: .regularExpression) != nil, "Panel.swift no longer \(what)")
        }
        let files = try FileManager.default.contentsOfDirectory(at: Self.appSources, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        var textViews = 0
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for pattern in [#"\bNSTextView\b"#, #"\bTextEditor\s*\("#] {
                textViews += (try? NSRegularExpression(pattern: pattern)).map {
                    $0.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text))
                } ?? 0
            }
        }
        #expect(textViews == 1, "the field editor's `: NSTextView` is the app's one text view; found \(textViews)")
    }

    /// Ladder round 1, m4: a tooltip is a system window whose level over the show is unconfirmed, so the
    /// one hint that matters — Reveal brings Finder forward and so ends the show — is on the button's face.
    @Test func revealSaysOnItsFaceThatItEndsTheShow() throws {
        let clips = try String(contentsOf: Self.appSources.appendingPathComponent("ClipsTab.swift"), encoding: .utf8)
        #expect(clips.contains(#"Button("Reveal in Finder (ends the show)", action: clips.reveal)"#))
    }

    /// A Picker with no style is a pop-up menu on macOS (in a Form, always), which opens beneath the show:
    /// every Picker in the app says it is segmented or a radio group, one style for each (X2b's Clips tab
    /// added four). A guard for new code: the app's pickers were all styled before.
    @Test func everyPickerDrawsInsideThePanel() throws {
        let files = try FileManager.default.contentsOfDirectory(at: Self.appSources, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        func count(_ pattern: String, in text: String) -> Int {
            (try? NSRegularExpression(pattern: pattern)).map { $0.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text)) } ?? -1
        }
        var pickers = 0
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            let made = count(#"\bPicker\s*\("#, in: text)
            let styled = count(#"\.pickerStyle\(\s*\.(segmented|radioGroup)\s*\)"#, in: text)
            #expect(made == styled, "\(file.lastPathComponent): \(made) Picker(s), \(styled) segmented or radio-group style(s)")
            pickers += made
        }
        #expect(pickers >= 9)
    }
}
