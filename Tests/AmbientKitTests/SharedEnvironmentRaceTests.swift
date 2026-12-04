import Foundation
import Testing
@testable import AmbientKit

// The pin for `.sharedEnvironment` (notes/vx-1152-plan.md, F-A1): each test the sweep found able to lose to another
// suite's write, run whole while another task writes `AmbientEnvironment.shared` as the other suites do — a show of
// another visitor (another zone, clock, clock style and box) pinning it for its call and letting it go, and
// big-sur's bare pin of `now` and its let-go — from before the test starts until it ends, so the race is forced, not
// waited for. Both sides take the door the trait takes: with it the writer gives way the moment the reader waits, and
// the reader runs alone. This suite carries no trait itself; it takes the door by hand, once a side, and a trait would
// make it wait on itself.
//
// Without the door the writes land inside the reader's steps and builds: each read draws one of the writer's
// moments, and twins that read different moments part (each case reads the clock many times, or reads the box at
// several builds; the koi-only case runs three times, since koi-color reads its clock once a second).

@Suite struct SharedEnvironmentRaceTests {
    enum Reader: String, CaseIterable, Sendable {
        case remakeTwins, fixedSeedTwins, cityBillboard, boxToKeepClear, placingInitialiser

        func run() {
            switch self {
            case .remakeTwins: WebRemakeTests().theShowARemakeIsAskedOfIsUntouched()
            case .fixedSeedTwins:
                for _ in 0..<3 { WebGlueTests().aFixedSeedIsDeterministicAndTwoShowsDoNotDisturbEachOther() }
            case .cityBillboard: WebGlueTests().theCityBillboardTellsTheVisitorsLocalTime()
            case .boxToKeepClear: WebGlueTests().aBoxToKeepClearReachesTheCityWheneverItIsBuilt()
            case .placingInitialiser: SeasonRebuildTests().thePlacingInitialiserAtTheSeedsOwnPointBuildsThePlainScene()
            }
        }
    }

    @Test(arguments: Reader.allCases)
    func aReaderHoldsWhileAnotherSuiteWritesTheEnvironment(_ reader: Reader) async throws {
        let writer = Writer()
        let writing = Task.detached { await writer.write() }
        while !writer.started { try await Task.sleep(for: .milliseconds(1)) }
        await SharedEnvironmentDoor.shared.hold { reader.run() }
        writer.finish()
        await writing.value
        #expect(writer.writes > 0, "the writer wrote")
    }

    /// Another suite writing the environment: show calls of other visitors and big-sur's bare pin, back to back.
    final class Writer: @unchecked Sendable {
        private let lock = NSLock()
        private var isStarted = false, isDone = false, count = 0
        var started: Bool { lock.withLock { isStarted } }
        var writes: Int { lock.withLock { count } }
        func finish() { lock.withLock { isDone = true } }
        private var done: Bool { lock.withLock { isDone } }

        /// Visitors spread through the evening, the night and the dawn, each a moment no reader's own show stands at
        /// and each a different light on koi-color's pond: its true time (unix seconds, from a UTC midnight), its
        /// zone and its clock style. The boxes are the ones the glue's suites hand their shows.
        static let visitors: [(unix: Double, offset: Int, twelveHour: Bool)] = [
            (1_795_824_000 + 2 * 3600 + 5 * 60, -8 * 3600, true),    // 18:05 in Los Angeles
            (1_795_824_000 + 0 * 3600 + 40 * 60, -5 * 3600, false),  // 19:40 in New York
            (1_795_824_000 + 19 * 3600 + 20 * 60, 3600, true),       // 20:20 in Paris
            (1_795_824_000 + 12 * 3600 + 44 * 60, 9 * 3600, false),  // 21:44 in Tokyo
            (1_795_824_000 + 10 * 3600 + 30 * 60, -5 * 3600, true),  // 05:30 in New York
            (1_795_824_000 + 14 * 3600 + 12 * 60, -8 * 3600, false), // 06:12 in Los Angeles
        ]
        static let boxes: [SceneBox?] = [WebGlueTests.titleBox, nil, SceneBox(x: 10, y: 12, width: 100, height: 30)]

        static let engines: [WebEngine] = visitors.map { v in
            let e = WebEngine()
            e.setClock(unixSeconds: v.unix, utcOffsetSeconds: v.offset, follows: false)
            e.twelveHour = v.twelveHour
            return e
        }

        /// A moment's work while the environment is pinned, as a show draws or a test steps between its writes.
        static func spin() {
            let t = DispatchTime.now().uptimeNanoseconds
            while DispatchTime.now().uptimeNanoseconds - t < 2_000 {}
        }

        func write() async {
            await SharedEnvironmentDoor.shared.hold {
                lock.withLock { isStarted = true }
                let deadline = Date().addingTimeInterval(120)
                var k = 0
                repeat {
                    if k % 4 == 3 {
                        // big-sur's road: a bare pin of the scenes' clock, then the let-go
                        AmbientEnvironment.shared.now = Date(timeIntervalSince1970: Double(k % 5) * 250_000)
                        Self.spin()
                        AmbientEnvironment.shared.followWallClock()
                    } else {
                        // another suite's show: its visitor's clocks, zone, clock style and box for the call, then let go
                        WebShow.pinned(engine: Self.engines[k % Self.engines.count], clock: ShowClock(),
                                       keepClear: Self.boxes[k % Self.boxes.count]) { Self.spin() }
                    }
                    k += 1
                } while !done && !SharedEnvironmentDoor.shared.hasWaiters && Date() < deadline
                lock.withLock { count = k }
            }
        }
    }
}
