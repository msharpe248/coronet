/// A recognisable region shape that the generator can stamp onto a board.
public struct ShapeTemplate: Sendable, Hashable {
    public let name: String
    /// Cell offsets, normalised so the smallest row and column are 0, sorted row-major.
    public let cells: [Cell]

    /// Builds a template from ASCII art: `#` is a cell of the shape, anything else is empty.
    public init(name: String, art: [String]) {
        var cells: [Cell] = []
        for (r, line) in art.enumerated() {
            for (c, ch) in line.enumerated() where ch == "#" {
                cells.append(Cell(row: r, col: c))
            }
        }
        self.init(name: name, cells: cells)
    }

    public init(name: String, cells: [Cell]) {
        precondition(!cells.isEmpty, "a shape needs at least one cell")
        let minRow = cells.map(\.row).min()!
        let minCol = cells.map(\.col).min()!
        self.name = name
        self.cells = cells
            .map { Cell(row: $0.row - minRow, col: $0.col - minCol) }
            .sorted { ($0.row, $0.col) < ($1.row, $1.col) }
    }

    public var height: Int { cells.map(\.row).max()! + 1 }
    public var width: Int { cells.map(\.col).max()! + 1 }

    /// Every distinct rotation and mirror image of the shape.
    public var orientations: [ShapeTemplate] {
        var seen = Set<[Cell]>()
        var result: [ShapeTemplate] = []
        var current = cells
        for _ in 0..<4 {
            current = current.map { Cell(row: $0.col, col: -$0.row) }
            for mirrored in [false, true] {
                let variant = ShapeTemplate(
                    name: name,
                    cells: mirrored ? current.map { Cell(row: $0.row, col: -$0.col) } : current)
                if seen.insert(variant.cells).inserted {
                    result.append(variant)
                }
            }
        }
        return result
    }
}

public enum ShapeLibrary {
    public static let all: [ShapeTemplate] = [
        ShapeTemplate(name: "plus", art: [".#.", "###", ".#."]),
        ShapeTemplate(name: "T", art: ["###", ".#.", ".#."]),
        ShapeTemplate(name: "L", art: ["#.", "#.", "##"]),
        ShapeTemplate(name: "corner", art: ["#..", "#..", "###"]),
        ShapeTemplate(name: "square", art: ["##", "##"]),
        ShapeTemplate(name: "bar", art: ["####"]),
        ShapeTemplate(name: "S", art: [".##", "##."]),
        ShapeTemplate(name: "U", art: ["#.#", "###"]),
        ShapeTemplate(name: "stairs", art: ["#..", "##.", ".##"]),
        ShapeTemplate(name: "H", art: ["#.#", "###", "#.#"]),
        ShapeTemplate(name: "diamond", art: ["..#..", ".###.", "#####", ".###.", "..#.."]),
        ShapeTemplate(name: "heart", art: [".#.#.", "#####", "#####", ".###.", "..#.."]),
        ShapeTemplate(name: "arrow", art: ["..#..", ".###.", "#.#.#", "..#..", "..#.."]),
    ]

    public static func named(_ name: String) -> ShapeTemplate? {
        all.first { $0.name.lowercased() == name.lowercased() }
    }
}
