/// One line or region of a puzzle. Families are numbered with the layout's line
/// families first and the regions last.
public struct UnitRef: Hashable, Sendable {
    public let family: Int
    public let index: Int

    public init(family: Int, index: Int) {
        self.family = family
        self.index = index
    }
}

/// A board of any geometry: a layout plus the region each cell belongs to.
public struct Puzzle: Sendable, Hashable {
    public let layout: Layout
    /// Region id (0..<queenCount) of every cell, in the layout's cell order.
    public let regions: [Int]

    public init(layout: Layout, regions: [Int]) {
        precondition(regions.count == layout.cellCount, "one region id per cell")
        self.layout = layout
        self.regions = regions
    }

    /// Builds a puzzle from one string per display row, one letter per cell ("a" is region 0).
    public init?(layout: Layout, rows: [String]) {
        guard rows.count == layout.rows.count else { return nil }
        var regions = [Int](repeating: -1, count: layout.cellCount)
        for (cells, text) in zip(layout.rows, rows) {
            let scalars = Array(text.unicodeScalars)
            guard scalars.count == cells.count else { return nil }
            for (cell, scalar) in zip(cells, scalars) {
                let id = Int(scalar.value) - 97
                guard id >= 0, id < layout.queenCount else { return nil }
                regions[cell] = id
            }
        }
        self.init(layout: layout, regions: regions)
    }

    /// One string per display row, one letter per cell.
    public var rows: [String] {
        layout.rows.map { cells in
            String(String.UnicodeScalarView(cells.map { Unicode.Scalar(UInt8(97 + regions[$0])) }))
        }
    }

    /// The family index of the regions; every smaller index is a family of lines.
    public var regionFamily: Int { layout.lineOf.count }

    /// Unit index of every cell, per family: line families first, regions last.
    public var families: [[Int]] { layout.lineOf + [regions] }

    public func cells(in unit: UnitRef) -> [Int] {
        let family = families[unit.family]
        return (0..<layout.cellCount).filter { family[$0] == unit.index }
    }

    /// For each cell, the cells that cannot hold a queen at the same time:
    /// those sharing a line or region with it, and those touching it.
    public func peers() -> [[Int]] {
        let families = self.families
        return (0..<layout.cellCount).map { cell in
            let touching = Set(layout.touching[cell])
            return (0..<layout.cellCount).filter { other in
                other != cell && (touching.contains(other) || families.contains { $0[other] == $0[cell] })
            }
        }
    }

    /// The same puzzle with region ids renumbered in order of first appearance.
    public func canonicalized() -> Puzzle {
        var map = [Int](repeating: -1, count: layout.queenCount)
        var next = 0
        let renumbered = regions.map { id -> Int in
            if map[id] < 0 {
                map[id] = next
                next += 1
            }
            return map[id]
        }
        return Puzzle(layout: layout, regions: renumbered)
    }

    /// The one form shared by this puzzle and all its rotations and mirror images, so two
    /// puzzles are the same to a player exactly when these are equal.
    public func symmetryReduced() -> Puzzle {
        let images = layout.symmetries.map { landing -> Puzzle in
            var moved = regions
            for (cell, target) in landing.enumerated() {
                moved[target] = regions[cell]
            }
            return Puzzle(layout: layout, regions: moved).canonicalized()
        }
        return images.min { $0.regions.lexicographicallyPrecedes($1.regions) }!
    }

    /// How many cells each region has.
    public var regionSizes: [Int] {
        var sizes = [Int](repeating: 0, count: layout.queenCount)
        for id in regions { sizes[id] += 1 }
        return sizes
    }

    /// True when every region id is used and each region is one connected piece.
    public var isWellFormed: Bool {
        var seen = [Bool](repeating: false, count: layout.cellCount)
        var used = [Bool](repeating: false, count: layout.queenCount)
        for start in 0..<layout.cellCount where !seen[start] {
            let id = regions[start]
            guard id >= 0, id < layout.queenCount, !used[id] else { return false }
            used[id] = true
            seen[start] = true
            var stack = [start]
            while let cell = stack.popLast() {
                for other in layout.adjacent[cell] where !seen[other] && regions[other] == id {
                    seen[other] = true
                    stack.append(other)
                }
            }
        }
        return used.allSatisfy { $0 }
    }

    /// Checks a full set of queen cells against every rule.
    public func isSolution(_ queens: [Int]) -> Bool {
        guard queens.count == layout.queenCount, Set(queens).count == queens.count else { return false }
        for family in families where Set(queens.map { family[$0] }).count != queens.count {
            return false
        }
        let chosen = Set(queens)
        return queens.allSatisfy { cell in layout.touching[cell].allSatisfy { !chosen.contains($0) } }
    }
}
