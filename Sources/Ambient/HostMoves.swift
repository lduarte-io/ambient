import AmbientKit
import AppKit

// The show's moves, from whichever door asks for them — a key (KeyRule), the panel, a signal, the
// command road's request file — each one the Director's own move, logged in one plain line when it did
// something: NEXT, PREV, GOTO name, QUEUE name, UNQUEUE name, RESTART, SPEED 8x; and, when the command
// road asked for one the Director ignored, a line saying so ("PREV    ask: ignored, …").

extension Host {
    // MARK: Keys (rail 5: only Esc ends it)

    func keyPressed(_ key: KeyPress) {
        guard !finished else { return }
        switch KeyRule.show(key, settingsOpen: panel != nil) {
        case .endShow: finish("esc")
        case .nextScene: showNext(by: "key")
        case .previousScene: showPrevious(by: "key")
        case .faster: setSpeed(SpeedSteps.up(from: config.speed), by: "key")
        case .slower: setSpeed(SpeedSteps.down(from: config.speed), by: "key")
        case .normalSpeed: setSpeed(1, by: "key")
        case .restartScene: restartScene(by: "key")
        case .openScenes: openPanel(.scenes)
        case .openSettings: openPanel(.settings)
        case .closeSettings: panel?.close()
        case .swallow, .passToPane: break
        }
    }

    // MARK: Moves

    /// Runs one of the Director's moves and says what it began, if it began anything. A move the Director
    /// ignores (one made while a dissolve is under way; `prev`, shuffled, with nothing to go back to) is
    /// logged as ignored when the command road asked for it, which has already printed "asked"
    /// (AskFile.ignoredLine); a key's is not.
    private func move(_ word: String, by door: String, _ act: (Director) -> Void) {
        guard isUp, !finished, let director else { return }
        let before = director.incomingName
        act(director)
        guard before == nil, let to = director.incomingName else {
            if let line = AskFile.ignoredLine(word, door: door, dissolvingTo: before) { journal.line(line) }
            return
        }
        let pad = word.padding(toLength: max(8, word.count + 1), withPad: " ", startingAt: 0)
        journal.line("\(pad)\(door), dissolving from scene=\(director.currentName) to=\(to)")
    }

    /// Space, →, `bin/ambient next` (SIGUSR1), the panel: the queue's head, else the order's next.
    func showNext(by door: String) { move("NEXT", by: door) { $0.next() } }

    /// ←, `bin/ambient prev`: the scene before.
    func showPrevious(by door: String) { move("PREV", by: door) { $0.previous() } }

    /// R: the scene on screen afresh.
    func restartScene(by door: String) { move("RESTART", by: door) { $0.restart() } }

    /// The panel's Play, `bin/ambient scene NAME`: that scene now, on or off. A name no scene has is
    /// logged and dropped.
    func goTo(_ name: String, by door: String) {
        guard isUp, !finished, let director else { return }
        guard SceneRegistry.type(named: name) != nil else { return journal.line("GOTO    \(name) (\(door)): no scene of that name, dropped") }
        director.go(to: name)
        journal.line("GOTO    \(name) (\(door))")
        refreshPanel()
    }

    /// The panel's Next, `bin/ambient queue NAME`: plays after the queue so far. A name no scene has is
    /// logged and dropped; one already queued stays where it is.
    func enqueue(_ name: String, by door: String) {
        guard isUp, !finished, let director else { return }
        guard SceneRegistry.type(named: name) != nil else { return journal.line("QUEUE   \(name) (\(door)): no scene of that name, dropped") }
        guard !director.queue.contains(name) else { return }
        director.enqueue(name)
        journal.line("QUEUE   \(name) (\(door)), queue=\(director.queue.joined(separator: ","))")
        refreshPanel()
    }

    /// The panel's Next pressed again, or a ✕ in its footer: out of the queue.
    func dequeue(_ name: String, by door: String) {
        guard isUp, !finished, let director, director.queue.contains(name) else { return }
        director.dequeue(name)
        journal.line("UNQUEUE \(name) (\(door)), queue=\(director.queue.isEmpty ? "-" : director.queue.joined(separator: ","))")
        refreshPanel()
    }

    /// ↑ ↓ `1`: the same config change as the panel's Speed row — applied at once, saved sparse, logged
    /// by `adopt` — and the panel, if it is open, shows it.
    func setSpeed(_ speed: Double, by door: String) {
        var c = config
        c.speed = AmbientConfig.clampedSpeed(speed)
        guard c != config else { return }
        adopt(c, by: door)
        panel?.model.config = config
    }

    // MARK: The command road's requests (bin/ambient prev | scene NAME | queue NAME) — the next piece.

    /// The request file beside the state file (AskFile), polled four times a second with the stage:
    /// taken, done, and gone. Only while the show is up; one left from before it came up was removed
    /// unread at `declareUp`.
    func answerAsk() {
        guard isUp, !finished, let data = AskFile.take(at: options.askFile) else { return }
        switch AskFile.parse(data) {
        case .success(.previous): showPrevious(by: "ask")
        case .success(.go(let name)): goTo(name, by: "ask")
        case .success(.queue(let name)):
            if director?.queue.contains(name) == true { return journal.line("QUEUE   \(name) (ask): already queued") }
            enqueue(name, by: "ask")
        case .failure(let problem): journal.line("ASK     \(problem.words), dropped")
        }
    }
}
