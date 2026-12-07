/// One deduction: what was concluded and which lines or regions justify it. Drives hints.
public struct Step: Sendable {
    public let technique: Technique
    /// The units the reasoning starts from. For `.single`, the unit with one cell left.
    public let units: [UnitRef]
    /// The units they fit inside; for `.attack`, the unit that would be left empty.
    public let within: [UnitRef]
    /// The queen placed by this step, if any.
    public let placement: Int?
    /// The cells ruled out by this step.
    public let eliminations: [Int]
}

/// Logic solver and brute-force counter that work on any layout.
public enum PuzzleSolver {
    public struct Result: Sendable {
        public let solved: Bool
        /// The queen cells in display-row order, when solved.
        public let solution: [Int]?
        public let techniqueCounts: [Technique: Int]
        /// Which cells could still hold a queen when the solver stopped.
        public let candidates: [Bool]
        /// The deductions in order (empty unless steps were recorded).
        public let steps: [Step]

        public var hardest: Technique? { techniqueCounts.keys.max() }

        /// Weighted count of the deductions used; higher means harder.
        public var score: Int {
            techniqueCounts.reduce(0) { $0 + $1.key.weight * $1.value }
        }

        /// Candidate cells still undecided (0 when solved).
        public var unresolved: Int {
            candidates.filter { $0 }.count - techniqueCounts[.single, default: 0]
        }
    }

    /// Solves by deduction only, never by guessing. A board this finishes has exactly one solution.
    public static func solve(_ puzzle: Puzzle, maxSetSize: Int = 4, recordSteps: Bool = false) -> Result {
        var engine = Engine(puzzle, record: recordSteps)
        let maxK = min(maxSetSize, puzzle.layout.queenCount / 2)
        while engine.advance(maxK: maxK) {}
        let solved = !engine.contradiction && engine.queens == engine.unitCount
        var counts: [Technique: Int] = [:]
        for technique in Technique.allCases where engine.counts[technique.rawValue] > 0 {
            counts[technique] = engine.counts[technique.rawValue]
        }
        let solution = solved
            ? puzzle.layout.rows.map { row in row.first { engine.queen[$0] }! }
            : nil
        return Result(
            solved: solved, solution: solution, techniqueCounts: counts,
            candidates: engine.cand, steps: engine.steps)
    }

    /// The easiest deduction available from a partly solved board.
    ///
    /// `queens` and `crossed` are what the player has marked; both must be correct, or the
    /// result is meaningless. Cells ruled out directly by a placed queen need not be listed.
    public static func nextStep(
        _ puzzle: Puzzle, queens: [Int], crossed: [Int], maxSetSize: Int = 4
    ) -> Step? {
        var engine = Engine(puzzle, record: true)
        for cell in queens { engine.seed(queen: cell) }
        for cell in crossed where !engine.queen[cell] { engine.cand[cell] = false }
        _ = engine.advance(maxK: min(maxSetSize, puzzle.layout.queenCount / 2))
        return engine.contradiction ? nil : engine.steps.first
    }

    /// Brute force: up to `limit` solutions, each as queen cells in display-row order.
    public static func solutions(_ puzzle: Puzzle, limit: Int) -> [[Int]] {
        let layout = puzzle.layout
        let families = layout.lineOf.dropFirst() + [puzzle.regions]
        var used = [UInt32](repeating: 0, count: families.count)
        var blocked = [Int](repeating: 0, count: layout.cellCount)
        var chosen: [Int] = []
        var found: [[Int]] = []

        func search(_ row: Int) {
            if row == layout.rows.count {
                found.append(chosen)
                return
            }
            for cell in layout.rows[row] where blocked[cell] == 0 {
                let bits = families.map { UInt32(1) << UInt32($0[cell]) }
                if zip(used, bits).contains(where: { $0 & $1 != 0 }) { continue }
                for i in bits.indices { used[i] |= bits[i] }
                for other in layout.touching[cell] { blocked[other] += 1 }
                chosen.append(cell)
                search(row + 1)
                chosen.removeLast()
                for other in layout.touching[cell] { blocked[other] -= 1 }
                for i in bits.indices { used[i] &= ~bits[i] }
                if found.count >= limit { return }
            }
        }
        search(0)
        return found
    }
}

private struct Engine {
    let cellCount: Int
    /// Units per family: the number of queens.
    let unitCount: Int
    /// Unit index of every cell, per family. Line families first, regions last.
    let unitOf: [[Int]]
    let cellsOf: [[[Int]]]
    /// Cells that cannot hold a queen together with a given cell.
    let peers: [[Int]]
    let isPeer: [Bool]
    let record: Bool
    var cand: [Bool]
    var queen: [Bool]
    var queens = 0
    var contradiction = false
    var counts = [Int](repeating: 0, count: Technique.allCases.count)
    var steps: [Step] = []

    init(_ puzzle: Puzzle, record: Bool) {
        let n = puzzle.layout.cellCount
        cellCount = n
        unitCount = puzzle.layout.queenCount
        unitOf = puzzle.families
        cellsOf = unitOf.map { family in
            var units = [[Int]](repeating: [], count: puzzle.layout.queenCount)
            for (cell, unit) in family.enumerated() {
                units[unit].append(cell)
            }
            return units
        }
        peers = puzzle.peers()
        var isPeer = [Bool](repeating: false, count: n * n)
        for (cell, others) in peers.enumerated() {
            for other in others {
                isPeer[cell * n + other] = true
            }
        }
        self.isPeer = isPeer
        self.record = record
        cand = [Bool](repeating: true, count: n)
        queen = [Bool](repeating: false, count: n)
    }

    /// Marks a queen the player has already placed. Not recorded as a step.
    mutating func seed(queen cell: Int) {
        guard !queen[cell] else { return }
        for other in peers[cell] {
            cand[other] = false
        }
        cand[cell] = true
        queen[cell] = true
        queens += 1
    }

    private mutating func note(
        _ technique: Technique, units: [UnitRef], within: [UnitRef], placement: Int?, eliminations: [Int]
    ) {
        counts[technique.rawValue] += 1
        if record {
            steps.append(Step(
                technique: technique, units: units, within: within,
                placement: placement, eliminations: eliminations))
        }
    }

    /// Applies the easiest deduction available. Returns false when nothing more can be deduced.
    mutating func advance(maxK: Int) -> Bool {
        if contradiction { return false }
        if applySingles() { return true }
        if contradiction || queens == unitCount { return false }
        if maxK >= 1 && applySets(size: 1) { return true }
        if applyAttack() { return true }
        if maxK >= 2 {
            for k in 2...maxK where applySets(size: k) {
                return true
            }
        }
        return false
    }

    /// Places a queen in the first line or region that has exactly one candidate left.
    private mutating func applySingles() -> Bool {
        for (family, units) in cellsOf.enumerated() {
            for (index, unit) in units.enumerated() {
                var count = 0
                var last = -1
                for cell in unit where cand[cell] {
                    count += 1
                    last = cell
                }
                if count == 0 {
                    contradiction = true
                    return false
                }
                if count == 1 && !queen[last] {
                    let removed = record ? peers[last].filter { cand[$0] } : []
                    for other in peers[last] {
                        cand[other] = false
                    }
                    queen[last] = true
                    queens += 1
                    note(
                        .single, units: [UnitRef(family: family, index: index)], within: [],
                        placement: last, eliminations: removed)
                    return true
                }
            }
        }
        return false
    }

    /// Looks for `k` units of one family whose candidates all lie inside `k` units of another
    /// family. Those `k` units then hold all the queens of the other `k`, so every other
    /// candidate in them goes. Applies the first case that removes anything.
    private mutating func applySets(size k: Int) -> Bool {
        guard k >= 1, k < unitCount else { return false }
        let end: UInt32 = 1 << UInt32(unitCount)
        // Regions first: "this region fits on one line" is easier to see than the reverse.
        let regionsFirst = [unitOf.count - 1] + Array(0..<(unitOf.count - 1))
        for inner in regionsFirst {
            for outer in regionsFirst where outer != inner {
                var reach = [UInt32](repeating: 0, count: unitCount)
                for cell in 0..<cellCount where cand[cell] {
                    reach[unitOf[inner][cell]] |= 1 << UInt32(unitOf[outer][cell])
                }
                var subset: UInt32 = (1 << UInt32(k)) - 1
                while subset < end {
                    var union: UInt32 = 0
                    var bits = subset
                    while bits != 0 {
                        union |= reach[bits.trailingZeroBitCount]
                        bits &= bits - 1
                    }
                    if union.nonzeroBitCount == k {
                        var removed: [Int] = []
                        for cell in 0..<cellCount where cand[cell] {
                            let inOuter = (union >> UInt32(unitOf[outer][cell])) & 1 == 1
                            let inInner = (subset >> UInt32(unitOf[inner][cell])) & 1 == 1
                            if inOuter && !inInner {
                                cand[cell] = false
                                removed.append(cell)
                            }
                        }
                        if !removed.isEmpty {
                            let refs: (UInt32, Int) -> [UnitRef] = { mask, family in
                                (0..<32).filter { (mask >> UInt32($0)) & 1 == 1 }
                                    .map { UnitRef(family: family, index: $0) }
                            }
                            note(
                                Technique.forSet(size: k), units: refs(subset, inner),
                                within: refs(union, outer), placement: nil, eliminations: removed)
                            return true
                        }
                    }
                    // Next subset with the same number of bits (Gosper's hack).
                    let low = subset & (0 &- subset)
                    let ripple = subset + low
                    subset = (((ripple ^ subset) >> 2) / low) | ripple
                }
            }
        }
        return false
    }

    /// Removes every candidate where a queen would leave some other line or region empty.
    private mutating func applyAttack() -> Bool {
        var doomed: [(cell: Int, victim: UnitRef)] = []
        for cell in 0..<cellCount where cand[cell] && !queen[cell] {
            check: for family in unitOf.indices {
                for unit in 0..<unitCount where unit != unitOf[family][cell] {
                    let survives = cellsOf[family][unit].contains {
                        cand[$0] && !isPeer[cell * cellCount + $0]
                    }
                    if !survives {
                        doomed.append((cell, UnitRef(family: family, index: unit)))
                        break check
                    }
                }
            }
        }
        for (cell, victim) in doomed {
            cand[cell] = false
            note(.attack, units: [], within: [victim], placement: nil, eliminations: [cell])
        }
        return !doomed.isEmpty
    }
}
