import CoreGraphics
import PuzzleCore

/// Where every cell of a puzzle sits, in board units (a square cell is 1 wide).
struct BoardGeometry {
    struct Edge {
        let a: CGPoint
        let b: CGPoint
    }

    let centers: [CGPoint]
    let corners: [[CGPoint]]
    /// Edges on the rim of the board or between two regions.
    let borders: [Edge]
    /// Edges between two cells of the same region.
    let inner: [Edge]
    let bounds: CGRect
    /// Distance from a cell's centre to its corners.
    let cornerRadius: CGFloat
    /// Width of one cell.
    let cellWidth: CGFloat

    init(puzzle: Puzzle) {
        let layout = puzzle.layout
        var centers: [CGPoint] = []
        var corners: [[CGPoint]] = []
        switch layout.kind {
        case .square:
            cornerRadius = 0.5.squareRoot()
            cellWidth = 1
            for position in layout.positions {
                let x = CGFloat(position.col), y = CGFloat(position.row)
                centers.append(CGPoint(x: x + 0.5, y: y + 0.5))
                corners.append([
                    CGPoint(x: x, y: y), CGPoint(x: x + 1, y: y),
                    CGPoint(x: x + 1, y: y + 1), CGPoint(x: x, y: y + 1),
                ])
            }
        case .hex:
            let radius: CGFloat = 0.6
            cornerRadius = radius
            cellWidth = radius * 3.0.squareRoot()
            for position in layout.positions {
                let q = CGFloat(position.col), r = CGFloat(position.row)
                let centre = CGPoint(x: radius * 3.0.squareRoot() * (q + r / 2), y: radius * 1.5 * r)
                centers.append(centre)
                corners.append((0..<6).map { i in
                    let angle = CGFloat.pi / 180 * CGFloat(60 * i + 30)
                    return CGPoint(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
                })
            }
        }
        self.centers = centers
        self.corners = corners

        // An edge with one owner is the rim; with two owners of different regions, a region border.
        struct Key: Hashable {
            let a: Int, b: Int, c: Int, d: Int
        }
        var owners: [Key: (edge: Edge, cells: [Int])] = [:]
        var order: [Key] = []
        for (cell, polygon) in corners.enumerated() {
            for i in polygon.indices {
                let a = polygon[i], b = polygon[(i + 1) % polygon.count]
                let pa = (Int((a.x * 100).rounded()), Int((a.y * 100).rounded()))
                let pb = (Int((b.x * 100).rounded()), Int((b.y * 100).rounded()))
                let key = pa < pb ? Key(a: pa.0, b: pa.1, c: pb.0, d: pb.1) : Key(a: pb.0, b: pb.1, c: pa.0, d: pa.1)
                if owners[key] == nil {
                    owners[key] = (Edge(a: a, b: b), [])
                    order.append(key)
                }
                owners[key]!.cells.append(cell)
            }
        }
        var borders: [Edge] = [], inner: [Edge] = []
        for key in order {
            let (edge, cells) = owners[key]!
            if cells.count == 1 || puzzle.regions[cells[0]] != puzzle.regions[cells[1]] {
                borders.append(edge)
            } else {
                inner.append(edge)
            }
        }
        self.borders = borders
        self.inner = inner

        let xs = corners.flatMap { $0.map(\.x) }, ys = corners.flatMap { $0.map(\.y) }
        bounds = CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }

    /// How to draw the board inside a view: points per board unit, and where the board's origin lands.
    struct Fit {
        let scale: CGFloat
        let origin: CGPoint

        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(x: origin.x + p.x * scale, y: origin.y + p.y * scale)
        }

        func unit(_ p: CGPoint) -> CGPoint {
            CGPoint(x: (p.x - origin.x) / scale, y: (p.y - origin.y) / scale)
        }
    }

    func fit(in size: CGSize, padding: CGFloat) -> Fit {
        let scale = max(1, min((size.width - 2 * padding) / bounds.width, (size.height - 2 * padding) / bounds.height))
        let origin = CGPoint(
            x: (size.width - bounds.width * scale) / 2 - bounds.minX * scale,
            y: (size.height - bounds.height * scale) / 2 - bounds.minY * scale)
        return Fit(scale: scale, origin: origin)
    }

    /// The cell under a point given in board units, if any.
    func cell(at point: CGPoint) -> Int? {
        var best: Int?
        var bestDistance = CGFloat.infinity
        for (cell, centre) in centers.enumerated() {
            let distance = hypot(centre.x - point.x, centre.y - point.y)
            if distance < bestDistance {
                bestDistance = distance
                best = cell
            }
        }
        return bestDistance <= cornerRadius ? best : nil
    }
}
