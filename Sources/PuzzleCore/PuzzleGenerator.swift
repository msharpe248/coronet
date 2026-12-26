/// Builds levels that the logic solver can finish, so every level has one solution and
/// needs no guessing. Works on any layout.
public enum PuzzleGenerator {
    public struct Options: Sendable {
        public var layout: Layout
        /// Only levels graded at one of these difficulties are accepted.
        public var difficulties = Set(Difficulty.allCases)
        /// How many template shapes to stamp into each board (square boards only).
        public var shapeCount = 0
        public var shapePool = ShapeLibrary.all
        /// One-cell regions give a queen away for free, so they are limited. With 0, boards are
        /// built without them from the start.
        public var maxSingleCellRegions = 1
        public var maxAttempts = 5000
        /// How many border adjustments to try on a board that is not yet solvable.
        public var repairSteps = 300
        /// The largest group of lines or regions a player is expected to reason about together.
        public var maxSetSize = 4

        public init(layout: Layout) {
            self.layout = layout
        }
    }

    public struct Output: Sendable {
        public let puzzle: Puzzle
        /// The queen cells in display-row order.
        public let solution: [Int]
        public let analysis: PuzzleSolver.Result
        public let difficulty: Difficulty
        /// Names of the template shapes stamped into the board.
        public let shapes: [String]
        /// How many boards were tried before this one was accepted.
        public let attempts: Int
    }

    public static func generate<R: RandomNumberGenerator>(
        _ options: Options, using rng: inout R
    ) -> Output? {
        let layout = options.layout
        guard options.shapeCount == 0 || layout.kind == .square else { return nil }
        for attempt in 1...max(1, options.maxAttempts) {
            guard let queens = randomQueens(layout, using: &rng),
                  var draft = Draft(layout: layout, queens: queens, options: options, using: &rng)
            else { continue }

            var solved = PuzzleSolver.solve(draft.puzzle, maxSetSize: options.maxSetSize).solved
            if !solved {
                solved = draft.repair(steps: options.repairSteps, maxSetSize: options.maxSetSize, using: &rng)
            }
            guard solved, draft.singleCellRegions <= options.maxSingleCellRegions else { continue }

            let puzzle = draft.puzzle.canonicalized()
            let analysis = PuzzleSolver.solve(puzzle, maxSetSize: options.maxSetSize, recordSteps: true)
            guard analysis.solved, analysis.solution == queens else { continue }
            let difficulty = Difficulty(hardest: analysis.hardest)
            guard options.difficulties.contains(difficulty) else { continue }
            return Output(
                puzzle: puzzle, solution: queens, analysis: analysis, difficulty: difficulty,
                shapes: draft.shapes, attempts: attempt)
        }
        return nil
    }

    /// A random puzzle with no solvability guarantee beyond having at least one solution. For testing.
    public static func randomPuzzle<R: RandomNumberGenerator>(
        _ layout: Layout, using rng: inout R
    ) -> (puzzle: Puzzle, solution: [Int])? {
        guard let queens = randomQueens(layout, using: &rng),
              let draft = Draft(layout: layout, queens: queens, options: Options(layout: layout), using: &rng)
        else { return nil }
        return (draft.puzzle, queens)
    }

    /// A random legal placement: one queen per line of every family, none touching.
    static func randomQueens<R: RandomNumberGenerator>(_ layout: Layout, using rng: inout R) -> [Int]? {
        var used = [UInt32](repeating: 0, count: layout.lineOf.count)
        var blocked = [Int](repeating: 0, count: layout.cellCount)
        var chosen: [Int] = []
        return place(row: 0, layout, &used, &blocked, &chosen, using: &rng) ? chosen : nil
    }

    private static func place<R: RandomNumberGenerator>(
        row: Int, _ layout: Layout, _ used: inout [UInt32], _ blocked: inout [Int],
        _ chosen: inout [Int], using rng: inout R
    ) -> Bool {
        if row == layout.rows.count { return true }
        for cell in layout.rows[row].shuffled(using: &rng) where blocked[cell] == 0 {
            let bits = layout.lineOf.map { UInt32(1) << UInt32($0[cell]) }
            if zip(used, bits).contains(where: { $0 & $1 != 0 }) { continue }
            for i in bits.indices { used[i] |= bits[i] }
            for other in layout.touching[cell] { blocked[other] += 1 }
            chosen.append(cell)
            if place(row: row + 1, layout, &used, &blocked, &chosen, using: &rng) { return true }
            chosen.removeLast()
            for other in layout.touching[cell] { blocked[other] -= 1 }
            for i in bits.indices { used[i] &= ~bits[i] }
        }
        return false
    }
}

/// A board under construction. Region `i` is the one holding `queens[i]`.
private struct Draft {
    let layout: Layout
    let queens: [Int]
    var regions: [Int]
    /// Stamped shapes keep their outline: they never gain or lose cells.
    var frozen: [Bool]
    var shapes: [String] = []

    var puzzle: Puzzle { Puzzle(layout: layout, regions: regions) }

    var singleCellRegions: Int { puzzle.regionSizes.filter { $0 == 1 }.count }

    /// False when a region may not shrink to its queen's cell alone.
    let allowsSingleCells: Bool

    init?<R: RandomNumberGenerator>(
        layout: Layout, queens: [Int], options: PuzzleGenerator.Options, using rng: inout R
    ) {
        self.layout = layout
        self.queens = queens
        allowsSingleCells = options.maxSingleCellRegions > 0
        regions = [Int](repeating: -1, count: layout.cellCount)
        frozen = [Bool](repeating: false, count: layout.queenCount)
        for (id, cell) in queens.enumerated() {
            regions[cell] = id
        }
        for _ in 0..<options.shapeCount {
            guard stampShape(from: options.shapePool, using: &rng) else { return nil }
        }
        if !allowsSingleCells {
            guard pairUp(using: &rng) else { return nil }
        }
        guard grow(using: &rng) else { return nil }
    }

    /// Gives every region that is still only a queen a second cell. Fails if one is walled in.
    private mutating func pairUp<R: RandomNumberGenerator>(using rng: inout R) -> Bool {
        for id in queens.indices.shuffled(using: &rng) where !frozen[id] {
            let free = layout.adjacent[queens[id]].filter { regions[$0] < 0 }
            guard let cell = free.randomElement(using: &rng) else { return false }
            regions[cell] = id
        }
        return true
    }

    /// Places one template so that it covers exactly one queen and no other shape.
    private mutating func stampShape<R: RandomNumberGenerator>(
        from pool: [ShapeTemplate], using rng: inout R
    ) -> Bool {
        let n = layout.size
        let usable = pool.filter { $0.cells.count <= n * n / 4 && max($0.height, $0.width) < n }
        guard layout.kind == .square, !usable.isEmpty else { return false }
        for _ in 0..<200 {
            let template = usable.randomElement(using: &rng)!
            let shape = template.orientations.randomElement(using: &rng)!
            let top = Int.random(in: 0...(n - shape.height), using: &rng)
            let left = Int.random(in: 0...(n - shape.width), using: &rng)
            let cells = shape.cells.map { ($0.row + top) * n + $0.col + left }
            let owners = cells.map { regions[$0] }.filter { $0 >= 0 }
            guard owners.count == 1, !frozen[owners[0]] else { continue }
            for cell in cells {
                regions[cell] = owners[0]
            }
            frozen[owners[0]] = true
            shapes.append(template.name)
            return true
        }
        return false
    }

    /// Grows the unfrozen regions outward one cell at a time until the board is full.
    /// Each region has its own appetite, so sizes vary. Fails if a pocket cannot be reached.
    private mutating func grow<R: RandomNumberGenerator>(using rng: inout R) -> Bool {
        let count = layout.queenCount
        let appetite = (0..<count).map { _ -> Double in
            let x = Double.random(in: 0.15...1, using: &rng)
            return x * x
        }
        var unassigned = regions.filter { $0 < 0 }.count
        while unassigned > 0 {
            var frontier = [[Int]](repeating: [], count: count)
            for cell in 0..<layout.cellCount where regions[cell] < 0 {
                for other in layout.adjacent[cell] {
                    let id = regions[other]
                    if id >= 0 && !frozen[id] && frontier[id].last != cell {
                        frontier[id].append(cell)
                    }
                }
            }
            let total = (0..<count).reduce(0.0) { $0 + (frontier[$1].isEmpty ? 0 : appetite[$1]) }
            guard total > 0 else { return false }
            var pick = Double.random(in: 0..<total, using: &rng)
            var id = -1
            for candidate in 0..<count where !frontier[candidate].isEmpty {
                id = candidate
                pick -= appetite[candidate]
                if pick < 0 { break }
            }
            regions[frontier[id].randomElement(using: &rng)!] = id
            unassigned -= 1
        }
        return true
    }

    /// True if region `id` stays in one piece without `removed`.
    private func staysConnected(_ id: Int, without removed: Int) -> Bool {
        var seen = [Bool](repeating: false, count: layout.cellCount)
        seen[queens[id]] = true
        var stack = [queens[id]]
        var reached = 1
        while let cell = stack.popLast() {
            for other in layout.adjacent[cell]
            where !seen[other] && other != removed && regions[other] == id {
                seen[other] = true
                reached += 1
                stack.append(other)
            }
        }
        return reached == regions.filter { $0 == id }.count - 1
    }

    /// Moves border cells between neighbouring regions, keeping each change that leaves the
    /// logic solver with no more undecided cells than before. Returns true once solvable.
    mutating func repair<R: RandomNumberGenerator>(
        steps: Int, maxSetSize: Int, using rng: inout R
    ) -> Bool {
        let isQueen = Set(queens)
        var best = PuzzleSolver.solve(puzzle, maxSetSize: maxSetSize).unresolved
        for _ in 0..<steps {
            var move: (cell: Int, from: Int, to: Int)?
            for _ in 0..<40 {
                let cell = Int.random(in: 0..<layout.cellCount, using: &rng)
                let from = regions[cell]
                guard !frozen[from], !isQueen.contains(cell),
                      let other = layout.adjacent[cell].randomElement(using: &rng)
                else { continue }
                let to = regions[other]
                guard to != from, !frozen[to], staysConnected(from, without: cell) else { continue }
                if !allowsSingleCells && regions.filter({ $0 == from }).count == 2 { continue }
                move = (cell, from, to)
                break
            }
            guard let move else { return false }
            regions[move.cell] = move.to
            let result = PuzzleSolver.solve(puzzle, maxSetSize: maxSetSize)
            if result.solved { return true }
            if result.unresolved <= best {
                best = result.unresolved
            } else {
                regions[move.cell] = move.from
            }
        }
        return false
    }
}
