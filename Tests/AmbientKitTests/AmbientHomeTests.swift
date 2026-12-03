import Foundation
import Testing
@testable import AmbientKit

/// D4 (notes/vx-1152-plan.md, Unit B): Ambient's home, the one folder of its own four files — `~/.variorum`
/// where that is a directory, else `~/Library/Application Support/Ambient`. The pure rule both ways, and
/// the rule read on disk under a throwaway home across every shape `.variorum` can take there: the same
/// cases `bin/ambient`'s bash rule is pinned against (`CommandRoadHomeTests`), so the show and the road
/// agree on one home.
@Suite struct AmbientHomeTests {
    /// The shapes `.variorum` can take under a home, and the home each must give: only a directory, or a
    /// link to one, is `~/.variorum` (bash's `[ -d ]`).
    enum Shape: String, CaseIterable {
        case none, directory, linkToDirectory, file, linkToFile, linkToNothing

        var givesVariorum: Bool { self == .directory || self == .linkToDirectory }

        /// Makes `.variorum` this shape under `home` (a link's target sits beside it, under `home`).
        func make(under home: URL) throws {
            let fm = FileManager.default
            let variorum = home.appendingPathComponent(".variorum")
            let target = home.appendingPathComponent("elsewhere")
            switch self {
            case .none: break
            case .directory: try fm.createDirectory(at: variorum, withIntermediateDirectories: true)
            case .linkToDirectory:
                try fm.createDirectory(at: target, withIntermediateDirectories: true)
                try fm.createSymbolicLink(at: variorum, withDestinationURL: target)
            case .file: try Data("not a folder\n".utf8).write(to: variorum)
            case .linkToFile:
                try Data("not a folder\n".utf8).write(to: target)
                try fm.createSymbolicLink(at: variorum, withDestinationURL: target)
            case .linkToNothing: try fm.createSymbolicLink(at: variorum, withDestinationURL: target)
            }
        }
    }

    static func scratchHome() throws -> URL {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-home-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        return home
    }

    @Test func theRuleIsVariorumWhereItIsADirectoryElseAmbientsOwnFolder() {
        let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)
        #expect(AmbientHome.folder(home: home, variorumIsDirectory: true).path == "/Users/someone/.variorum")
        #expect(AmbientHome.folder(home: home, variorumIsDirectory: false).path
                == "/Users/someone/Library/Application Support/Ambient")
        // Ambient's own folder is the config's folder: the four files join her settings there.
        #expect(AmbientHome.ownFolder(home: home).path == "/Users/someone/Library/Application Support/Ambient")
        #expect(AmbientHome.fileNames == ["ambient.log", "ambient.state", "ambient.ask", "ambient.refusing"])
        // The request and the refusal's mark live beside the state file, so all four share its folder.
        for variorum in [true, false] {
            let folder = AmbientHome.folder(home: home, variorumIsDirectory: variorum)
            let state = folder.appendingPathComponent(AmbientHome.stateName)
            #expect(AskFile.url(besideState: state).deletingLastPathComponent().path == folder.path)
            #expect(RefusalMark.url(besideState: state).deletingLastPathComponent().path == folder.path)
        }
    }

    /// The rule as the disk answers it: `.variorum` a directory or a link to one gives `~/.variorum`; none,
    /// a file, a link to a file and a link to nothing give Ambient's own folder.
    @Test(arguments: Shape.allCases)
    func theDiskAnswersAsBashsDashDDoes(_ shape: Shape) throws {
        let home = try Self.scratchHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try shape.make(under: home)
        #expect(AmbientHome.variorumIsDirectory(home: home) == shape.givesVariorum, "\(shape)")
        let expected = shape.givesVariorum ? AmbientHome.variorumFolder(home: home) : AmbientHome.ownFolder(home: home)
        #expect(AmbientHome.folder(home: home).path == expected.path, "\(shape)")
    }

    /// The default stage lock is not one of Ambient's files: it stays `~/.variorum/stage.d` whatever the home.
    @Test func theDefaultLockNeverMoves() {
        #expect(StageClaim.defaultLockDirectory.path
                == FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".variorum/stage.d").path)
    }
}
