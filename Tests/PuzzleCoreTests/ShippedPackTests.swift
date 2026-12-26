import XCTest
@testable import PuzzleCore

/// Checks the packs in the app's own folder.
final class ShippedPackTests: XCTestCase {
    /// The packs of version 1.0. They were made before one-cell regions were ruled out.
    static let firstPacks: Set = ["first-steps", "honeycomb", "patchwork", "shapes", "grand-boards"]

    private func packs() throws -> [Pack] {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../App/Coronet/Resources/Packs").standardizedFileURL
        let catalog = try JSONDecoder().decode(
            Catalog.self, from: Data(contentsOf: folder.appendingPathComponent("catalog.json")))
        return try catalog.packs.map { entry in
            let pack = try Pack.decode(Data(contentsOf: folder.appendingPathComponent("\(entry.file).json")))
            XCTAssertEqual(pack.id, entry.id)
            return pack
        }
    }

    /// Runs a check on every level, several at a time, and lists the levels that fail it.
    private func failures(_ packs: [Pack], _ passes: @escaping @Sendable (Level) -> Bool) async -> [String] {
        await withTaskGroup(of: String?.self) { group in
            for pack in packs {
                for level in pack.levels {
                    group.addTask { passes(level) ? nil : "\(pack.id) \(level.id)" }
                }
            }
            return await group.reduce(into: []) { if let name = $1 { $0.append(name) } }
        }
    }

    func testLevelsAreNumberedFromOne() throws {
        for pack in try packs() {
            XCTAssertEqual(pack.levels.map(\.id), Array(1...pack.levels.count), pack.id)
        }
    }

    /// A board the logic solver finishes has exactly one solution and needs no guessing.
    func testEveryLevelIsSolvedByLogic() async throws {
        let failed = await failures(try packs()) { level in
            guard let puzzle = level.puzzle else { return false }
            let result = PuzzleSolver.solve(puzzle)
            return result.solved && result.solution == level.solutionCells(in: puzzle.layout)
                && Difficulty(hardest: result.hardest) == level.difficulty
        }
        XCTAssertEqual(failed, [])
    }

    func testLaterPacksGiveNoQueenAway() async throws {
        let later = try packs().filter { !Self.firstPacks.contains($0.id) }
        let failed = await failures(later) { level in
            guard let puzzle = level.puzzle else { return false }
            return puzzle.isWellFormed && !puzzle.regionSizes.contains(1)
        }
        XCTAssertEqual(failed, [])
    }

    /// No puzzle appears twice, not even turned or mirrored, in any pack.
    func testNoPuzzleRepeats() throws {
        var seen: [Puzzle: String] = [:]
        for pack in try packs() {
            for level in pack.levels {
                let name = "\(pack.id) \(level.id)"
                if let earlier = seen.updateValue(name, forKey: level.puzzle!.symmetryReduced()) {
                    XCTFail("\(name) repeats \(earlier)")
                }
            }
        }
    }
}
