/// The geometry of a board, independent of how it is coloured into regions.
///
/// Every layout has several families of straight lines (two for squares, three for hexagons).
/// Each line of each family, and each region, must hold exactly one queen.
public struct Layout: Sendable, Hashable {
    public enum Kind: String, Codable, Sendable {
        case square, hex
    }

    public let kind: Kind
    /// Side length: cells per side for a square board, hexagons per edge for a hexagon board.
    public let size: Int
    /// How many queens the board holds; also the number of lines per family and of regions.
    public let queenCount: Int
    /// Grid position of each cell: (row, column) for squares, axial (r, q) for hexagons.
    public let positions: [Cell]
    /// For each family of lines, the line index of every cell.
    public let lineOf: [[Int]]
    /// For each cell, the cells too close to also hold a queen.
    public let touching: [[Int]]
    /// For each cell, the cells sharing an edge with it. Regions are connected through these.
    public let adjacent: [[Int]]
    /// The cells of each display row (the first line family), left to right.
    public let rows: [[Int]]

    public var cellCount: Int { positions.count }

    public static func square(size n: Int) -> Layout {
        precondition(n >= 4 && n <= 16, "square size must be 4...16")
        var positions: [Cell] = []
        for r in 0..<n {
            for c in 0..<n {
                positions.append(Cell(row: r, col: c))
            }
        }
        return Layout(
            kind: .square, size: n, queenCount: n, positions: positions,
            lines: { [$0.row, $0.col] },
            edgeSteps: [(0, 1), (0, -1), (1, 0), (-1, 0)],
            touchSteps: [(0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)])
    }

    /// A hexagon-shaped board of hexagon cells with `side` cells along each edge.
    public static func hex(side: Int) -> Layout {
        precondition(side >= 2 && side <= 8, "hex side must be 2...8")
        let radius = side - 1
        var positions: [Cell] = []
        for r in -radius...radius {
            for q in max(-radius, -radius - r)...min(radius, radius - r) {
                positions.append(Cell(row: r, col: q))
            }
        }
        // Hexagons only ever meet along an edge, so touching and adjacent are the same six cells.
        let steps = [(0, 1), (0, -1), (1, 0), (-1, 0), (1, -1), (-1, 1)]
        return Layout(
            kind: .hex, size: side, queenCount: 2 * radius + 1, positions: positions,
            lines: { [$0.row + radius, $0.col + radius, radius - $0.row - $0.col] },
            edgeSteps: steps, touchSteps: steps)
    }

    /// Every rotation and mirror image of the board, the board as it is among them. Each is the
    /// cell that every cell lands on: 8 for a square, 12 for a hexagon.
    public var symmetries: [[Int]] {
        let last = size - 1
        let turn: (Cell) -> Cell = switch kind {
        case .square: { Cell(row: $0.col, col: last - $0.row) }
        case .hex: { Cell(row: $0.row + $0.col, col: -$0.row) }
        }
        var index: [Cell: Int] = [:]
        for (i, position) in positions.enumerated() {
            index[position] = i
        }
        var result: [[Int]] = []
        // Swapping the two coordinates mirrors either kind of board.
        for start in [positions, positions.map { Cell(row: $0.col, col: $0.row) }] {
            var current = start
            for _ in 0..<(kind == .square ? 4 : 6) {
                result.append(current.map { index[$0]! })
                current = current.map(turn)
            }
        }
        return result
    }

    private init(
        kind: Kind, size: Int, queenCount: Int, positions: [Cell],
        lines: (Cell) -> [Int], edgeSteps: [(Int, Int)], touchSteps: [(Int, Int)]
    ) {
        self.kind = kind
        self.size = size
        self.queenCount = queenCount
        self.positions = positions
        var index: [Cell: Int] = [:]
        for (i, position) in positions.enumerated() {
            index[position] = i
        }
        let perCell = positions.map(lines)
        lineOf = (0..<perCell[0].count).map { family in perCell.map { $0[family] } }
        let reach: ([(Int, Int)]) -> [[Int]] = { steps in
            positions.map { p in
                steps.compactMap { index[Cell(row: p.row + $0.0, col: p.col + $0.1)] }
            }
        }
        adjacent = reach(edgeSteps)
        touching = reach(touchSteps)
        var rows = [[Int]](repeating: [], count: queenCount)
        for (i, line) in lineOf[0].enumerated() {
            rows[line].append(i)
        }
        self.rows = rows
    }
}
