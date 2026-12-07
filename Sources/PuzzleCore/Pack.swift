import Foundation

public enum Difficulty: String, Codable, CaseIterable, Sendable, Comparable {
    case easy, medium, hard, expert

    /// Grades a solved board by the hardest deduction it needs.
    public init(hardest: Technique?) {
        switch hardest {
        case nil, .single?, .confinement?: self = .easy
        case .attack?, .pair?: self = .medium
        case .triple?: self = .hard
        case .largeSet?: self = .expert
        }
    }

    private var order: Int { Difficulty.allCases.firstIndex(of: self)! }

    public static func < (lhs: Difficulty, rhs: Difficulty) -> Bool {
        lhs.order < rhs.order
    }
}

/// One puzzle as stored in a pack file.
public struct Level: Codable, Sendable, Identifiable, Hashable {
    /// Position in the pack, starting at 1.
    public var id: Int
    public var geometry: Layout.Kind
    /// Cells per side for squares; cells along each edge for hexagons.
    public var size: Int
    /// One string per row, one letter per cell; each letter is a region.
    public var regions: [String]
    /// The queen's position within each row, counted from the left.
    public var solution: [Int]
    public var difficulty: Difficulty
    /// Weighted count of the deductions needed; higher is harder.
    public var score: Int
    /// Names of the template shapes stamped into this level.
    public var shapes: [String]

    public init(
        id: Int, geometry: Layout.Kind, size: Int, regions: [String], solution: [Int],
        difficulty: Difficulty, score: Int, shapes: [String]
    ) {
        self.id = id
        self.geometry = geometry
        self.size = size
        self.regions = regions
        self.solution = solution
        self.difficulty = difficulty
        self.score = score
        self.shapes = shapes
    }

    public var layout: Layout {
        geometry == .hex ? .hex(side: size) : .square(size: size)
    }

    public var puzzle: Puzzle? {
        Puzzle(layout: layout, rows: regions)
    }

    /// The solution as cell indices, in row order.
    public func solutionCells(in layout: Layout) -> [Int] {
        zip(layout.rows, solution).map { row, position in row[position] }
    }
}

/// A named collection of levels, shipped with the app as a JSON file.
public struct Pack: Codable, Sendable, Identifiable {
    public static let currentFormat = 2

    public var format: Int
    public var id: String
    public var name: String
    public var levels: [Level]

    public init(id: String, name: String, levels: [Level]) {
        self.format = Pack.currentFormat
        self.id = id
        self.name = name
        self.levels = levels
    }

    public func encoded(pretty: Bool = false) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> Pack {
        try JSONDecoder().decode(Pack.self, from: data)
    }
}

/// The list of packs the app offers. Adding, resizing or freeing a pack is a change here
/// and in the pack files, never in the app's code.
public struct Catalog: Codable, Sendable {
    public struct Entry: Codable, Sendable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var subtitle: String
        /// File name of the pack, without extension.
        public var file: String
        /// Free packs are playable without the purchase.
        public var free: Bool

        public init(id: String, name: String, subtitle: String, file: String, free: Bool) {
            self.id = id
            self.name = name
            self.subtitle = subtitle
            self.file = file
            self.free = free
        }
    }

    public var format: Int
    /// The one-time purchase that unlocks every paid pack.
    public var unlockProductID: String
    public var packs: [Entry]

    public init(unlockProductID: String, packs: [Entry]) {
        self.format = 1
        self.unlockProductID = unlockProductID
        self.packs = packs
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}
