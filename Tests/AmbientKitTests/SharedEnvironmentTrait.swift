import Foundation
import Testing
@testable import AmbientKit

// `AmbientEnvironment.shared` is one per process. A `WebShow` pins it for each call and lets it go after; big-sur's
// and wildflowers' clock tests pin it themselves; and the city, the reef, the shore and koi-color read it while they
// are built and stepped on the shared road (their public initialisers, a Director, a show). Swift Testing runs
// suites in parallel, and `.serialized` orders the tests of one suite only, so a write from another suite can land
// inside a step and part two twin shows (notes/vx-1152-plan.md, F-A1).
//
// The rule: a test that writes the shared environment, directly or through a show, or whose oracle depends on what
// a scene reads from it, takes `.sharedEnvironment`; those test cases run one at a time across the whole target. A
// test that only reads it, with an oracle that holds whatever it reads, needs nothing (the plan's F-A1 sweep names
// each). A holder never takes the door again inside itself: it would wait on itself.

struct SharedEnvironmentTrait: TestTrait, SuiteTrait, TestScoping {
    /// On a suite it reaches every test case in it, and each holds the door for its own run.
    var isRecursive: Bool { true }

    func provideScope(for test: Test, testCase: Test.Case?,
                      performing function: @Sendable () async throws -> Void) async throws {
        try await SharedEnvironmentDoor.shared.hold { try await function() }
    }
}

extension Trait where Self == SharedEnvironmentTrait {
    /// One test case at a time, target-wide, among the tests that write `AmbientEnvironment.shared` or read it
    /// for their oracle.
    static var sharedEnvironment: Self { Self() }
}

/// The door the trait takes: one holder at a time, the others waiting in the order they came. Waiting suspends the
/// task; it never blocks one of Swift Testing's threads.
final class SharedEnvironmentDoor: @unchecked Sendable {
    static let shared = SharedEnvironmentDoor()

    private let lock = NSLock()
    private var held = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    /// Whether anyone is waiting at the door (the race pin's writer gives way when someone is).
    var hasWaiters: Bool { lock.withLock { !waiting.isEmpty } }

    /// Runs `body` holding the door.
    func hold<T>(_ body: () async throws -> T) async rethrows -> T {
        await enter()
        defer { leave() }
        return try await body()
    }

    private func enter() async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let free = lock.withLock {
                if held {
                    waiting.append(c)
                    return false
                }
                held = true
                return true
            }
            if free { c.resume() }
        }
    }

    /// Hands the door to the first waiting, or leaves it free.
    private func leave() {
        let next = lock.withLock { () -> CheckedContinuation<Void, Never>? in
            guard !waiting.isEmpty else {
                held = false
                return nil
            }
            return waiting.removeFirst()
        }
        next?.resume()
    }
}
