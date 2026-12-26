import XCTest
@testable import PuzzleCore

final class PuzzleCoreTests: XCTestCase {
    let layouts: [Layout] = [.square(size: 6), .square(size: 8), .hex(side: 3), .hex(side: 4), .hex(side: 5)]

    func testSquareLayoutShape() {
        let layout = Layout.square(size: 5)
        XCTAssertEqual(layout.cellCount, 25)
        XCTAssertEqual(layout.queenCount, 5)
        XCTAssertEqual(layout.lineOf.count, 2)
        XCTAssertEqual(layout.touching[12].count, 8)
        XCTAssertEqual(layout.adjacent[12].count, 4)
        XCTAssertEqual(layout.touching[0].count, 3)
    }

    func testHexLayoutShape() {
        let layout = Layout.hex(side: 3)
        XCTAssertEqual(layout.cellCount, 19)
        XCTAssertEqual(layout.queenCount, 5)
        XCTAssertEqual(layout.lineOf.count, 3)
        XCTAssertEqual(layout.rows.map(\.count), [3, 4, 5, 4, 3])
        for family in layout.lineOf {
            XCTAssertEqual(Set(family), Set(0..<5))
        }
        XCTAssertEqual(layout.adjacent.map(\.count).max(), 6)
        XCTAssertEqual(layout.adjacent.map(\.count).min(), 3)
    }

    func testStripedSquareHasTwoSolutions() {
        // Each row is its own region, so only the no-touching rule matters: two placements on 4x4.
        let puzzle = Puzzle(layout: .square(size: 4), rows: ["aaaa", "bbbb", "cccc", "dddd"])!
        XCTAssertEqual(PuzzleSolver.solutions(puzzle, limit: 10).count, 2)
        XCTAssertTrue(puzzle.isSolution([1, 7, 8, 14]))
        XCTAssertFalse(puzzle.isSolution([0, 5, 10, 15]))
        XCTAssertTrue(puzzle.isWellFormed)
        XCTAssertFalse(Puzzle(layout: .square(size: 4), rows: ["abab", "aabb", "ccdd", "ccdd"])!.isWellFormed)
        XCTAssertNil(Puzzle(layout: .square(size: 4), rows: ["aab", "aabb", "ccdd", "ccdd"]))
    }

    /// The logic solver must never rule out a cell that belongs to a real solution.
    func testSolverNeverEliminatesASolution() {
        var rng = SeededRNG(seed: 21)
        var checked = 0
        for layout in layouts {
            for _ in 0..<50 {
                guard let (puzzle, intended) = PuzzleGenerator.randomPuzzle(layout, using: &rng) else { continue }
                XCTAssertTrue(puzzle.isSolution(intended))
                let solutions = PuzzleSolver.solutions(puzzle, limit: 300)
                let result = PuzzleSolver.solve(puzzle)
                for solution in solutions + [intended] {
                    for cell in solution {
                        XCTAssertTrue(result.candidates[cell], "eliminated a solution cell on \(puzzle.rows)")
                    }
                }
                if result.solved {
                    XCTAssertEqual(solutions, [result.solution!])
                }
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 200)
    }

    func testGeneratedLevelsAreUniqueAndLogical() {
        var rng = SeededRNG(seed: 41)
        for layout in layouts {
            for _ in 0..<4 {
                guard let level = PuzzleGenerator.generate(PuzzleGenerator.Options(layout: layout), using: &rng)
                else { return XCTFail("no level for \(layout.kind) \(layout.size)") }
                XCTAssertTrue(level.puzzle.isWellFormed)
                XCTAssertTrue(level.puzzle.isSolution(level.solution))
                XCTAssertEqual(PuzzleSolver.solutions(level.puzzle, limit: 2), [level.solution])
                XCTAssertEqual(Puzzle(layout: layout, rows: level.puzzle.rows), level.puzzle)
                XCTAssertFalse(level.analysis.steps.isEmpty)
            }
        }
    }

    func testSameSeedGivesSameLevel() {
        var first = SeededRNG(seed: 99)
        var second = SeededRNG(seed: 99)
        let options = PuzzleGenerator.Options(layout: .hex(side: 5))
        let a = PuzzleGenerator.generate(options, using: &first)
        let b = PuzzleGenerator.generate(options, using: &second)
        XCTAssertNotNil(a)
        XCTAssertEqual(a?.puzzle, b?.puzzle)
        XCTAssertEqual(a?.solution, b?.solution)
    }

    func testStampedShapesAppearOnTheBoard() {
        var rng = SeededRNG(seed: 5)
        var options = PuzzleGenerator.Options(layout: .square(size: 8))
        options.shapeCount = 2
        for _ in 0..<5 {
            guard let level = PuzzleGenerator.generate(options, using: &rng) else {
                return XCTFail("no shaped level")
            }
            XCTAssertEqual(level.shapes.count, 2)
            let outlines = Set((0..<8).map { id -> [Cell] in
                let cells = (0..<64).filter { level.puzzle.regions[$0] == id }.map { Cell(row: $0 / 8, col: $0 % 8) }
                return ShapeTemplate(name: "", cells: cells).cells
            })
            for name in level.shapes {
                let template = ShapeLibrary.named(name)!
                XCTAssertTrue(
                    template.orientations.contains { outlines.contains($0.cells) },
                    "\(name) not found on \(level.puzzle.rows)")
            }
        }
    }

    func testShapeOrientations() {
        XCTAssertEqual(ShapeLibrary.named("square")!.orientations.count, 1)
        XCTAssertEqual(ShapeLibrary.named("bar")!.orientations.count, 2)
        XCTAssertEqual(ShapeLibrary.named("L")!.orientations.count, 8)
        XCTAssertEqual(ShapeLibrary.named("plus")!.orientations.count, 1)
    }

    /// Following hints from an empty board, one step at a time, must reach the solution.
    func testHintsLeadToTheSolution() {
        var rng = SeededRNG(seed: 61)
        for layout in [Layout.square(size: 7), .hex(side: 5)] {
            for _ in 0..<5 {
                let level = PuzzleGenerator.generate(PuzzleGenerator.Options(layout: layout), using: &rng)!
                var queens: [Int] = []
                var crossed = Set<Int>()
                var steps = 0
                while queens.count < layout.queenCount {
                    guard let step = PuzzleSolver.nextStep(level.puzzle, queens: queens, crossed: Array(crossed))
                    else { return XCTFail("hint ran dry on \(level.puzzle.rows)") }
                    if let cell = step.placement {
                        XCTAssertTrue(level.solution.contains(cell))
                        queens.append(cell)
                    }
                    XCTAssertTrue(step.eliminations.allSatisfy { !level.solution.contains($0) })
                    XCTAssertFalse(step.placement == nil && step.eliminations.isEmpty)
                    crossed.formUnion(step.eliminations)
                    steps += 1
                    XCTAssertLessThan(steps, 2000)
                }
                XCTAssertEqual(queens.sorted(), level.solution.sorted())
            }
        }
    }

    func testSymmetries() {
        for layout in layouts {
            let images = layout.symmetries
            XCTAssertEqual(Set(images).count, layout.kind == .square ? 8 : 12)
            for landing in images {
                XCTAssertEqual(landing.sorted(), Array(0..<layout.cellCount))
                for cell in 0..<layout.cellCount {
                    XCTAssertEqual(Set(layout.touching[cell].map { landing[$0] }), Set(layout.touching[landing[cell]]))
                }
            }
        }
    }

    func testTurnedAndMirroredPuzzlesReduceToTheSameOne() {
        var rng = SeededRNG(seed: 8)
        for layout in layouts {
            let puzzle = PuzzleGenerator.randomPuzzle(layout, using: &rng)!.puzzle
            let other = PuzzleGenerator.randomPuzzle(layout, using: &rng)!.puzzle
            for landing in layout.symmetries {
                var moved = puzzle.regions
                for (cell, target) in landing.enumerated() { moved[target] = puzzle.regions[cell] }
                XCTAssertEqual(Puzzle(layout: layout, regions: moved).symmetryReduced(), puzzle.symmetryReduced())
            }
            XCTAssertNotEqual(other.symmetryReduced(), puzzle.symmetryReduced())
        }
    }

    func testBoardsWithoutSingleCells() {
        var rng = SeededRNG(seed: 13)
        for layout in layouts where layout.size > 3 {
            var options = PuzzleGenerator.Options(layout: layout)
            options.maxSingleCellRegions = 0
            for _ in 0..<5 {
                guard let level = PuzzleGenerator.generate(options, using: &rng) else { return XCTFail("no level") }
                XCTAssertGreaterThan(level.puzzle.regionSizes.min()!, 1)
                XCTAssertTrue(level.puzzle.isWellFormed)
            }
        }
    }

    func testPackRoundTrip() throws {
        var rng = SeededRNG(seed: 3)
        let layout = Layout.hex(side: 4)
        let generated = PuzzleGenerator.generate(PuzzleGenerator.Options(layout: layout), using: &rng)!
        let positions = zip(layout.rows, generated.solution).map { row, cell in row.firstIndex(of: cell)! }
        let level = Level(
            id: 1, geometry: .hex, size: 4, regions: generated.puzzle.rows, solution: positions,
            difficulty: generated.difficulty, score: generated.analysis.score, shapes: [])
        let decoded = try Pack.decode(Pack(id: "test", name: "Test", levels: [level]).encoded())
        XCTAssertEqual(decoded.levels, [level])
        XCTAssertEqual(decoded.levels[0].puzzle, generated.puzzle)
        XCTAssertEqual(decoded.levels[0].solutionCells(in: layout), generated.solution)
        XCTAssertEqual(decoded.format, Pack.currentFormat)
    }
}
