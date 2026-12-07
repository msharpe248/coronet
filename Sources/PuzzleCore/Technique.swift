/// A cell position on a board: (row, column) for squares, axial (r, q) for hexagons.
public struct Cell: Hashable, Sendable, Codable {
    public let row: Int
    public let col: Int

    public init(row: Int, col: Int) {
        self.row = row
        self.col = col
    }
}

/// The deductions the logic solver knows, ordered from easiest to hardest.
public enum Technique: Int, Sendable, Comparable, CaseIterable {
    /// A line or region has only one cell left, so the queen goes there.
    case single
    /// One line or region fits entirely inside another.
    case confinement
    /// A queen here would leave some other line or region with no cell left.
    case attack
    /// Two lines or regions fit inside two others.
    case pair
    /// Three fit inside three.
    case triple
    /// Four or more fit inside the same number.
    case largeSet

    public static func < (lhs: Technique, rhs: Technique) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// How much one use of this technique adds to a level's difficulty score.
    public var weight: Int {
        switch self {
        case .single: return 0
        case .confinement: return 1
        case .attack: return 2
        case .pair: return 3
        case .triple: return 6
        case .largeSet: return 10
        }
    }

    static func forSet(size k: Int) -> Technique {
        switch k {
        case 1: return .confinement
        case 2: return .pair
        case 3: return .triple
        default: return .largeSet
        }
    }
}
