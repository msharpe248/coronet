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
    /// Both ends of every row, column and diagonal, two per line.
    let lineEnds: [LineEnd]

    /// One end of a line: the place on the rim where it leaves the board.
    struct LineEnd {
        let unit: UnitRef
        /// The last cell of the line at this end.
        let cell: Int
        /// The middle of that cell's outer side.
        let anchor: CGPoint
        /// A step of length one that points out of the board along the line.
        let outward: CGPoint
    }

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

        // A line runs straight, so its two ends are the cells furthest apart along it.
        var ends: [LineEnd] = []
        for (family, lineOf) in layout.lineOf.enumerated() {
            for index in 0..<layout.queenCount {
                let line = lineOf.indices.filter { lineOf[$0] == index }
                let x = line.map { centers[$0].x }, y = line.map { centers[$0].y }
                guard line.count > 1, let minX = x.min(), let maxX = x.max(), let minY = y.min(), let maxY = y.max() else { continue }
                let wide = (maxX - minX) >= (maxY - minY)
                let sorted = line.sorted { wide ? centers[$0].x < centers[$1].x : centers[$0].y < centers[$1].y }
                let first = centers[sorted.first!], last = centers[sorted.last!]
                let length = hypot(last.x - first.x, last.y - first.y)
                let step = CGPoint(x: (last.x - first.x) / length, y: (last.y - first.y) / length)
                for (cell, sign) in [(sorted.first!, CGFloat(-1)), (sorted.last!, CGFloat(1))] {
                    let outward = CGPoint(x: step.x * sign, y: step.y * sign)
                    let centre = centers[cell]
                    ends.append(LineEnd(
                        unit: UnitRef(family: family, index: index), cell: cell,
                        anchor: CGPoint(x: centre.x + outward.x * cellWidth / 2, y: centre.y + outward.y * cellWidth / 2),
                        outward: outward))
                }
            }
        }
        lineEnds = ends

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

    /// The cell a point is truly inside. `cell(at:)` is more forgiving and also takes a
    /// touch just off the rim, which here has to count as the edge of the board.
    func cell(containing point: CGPoint) -> Int? {
        guard let cell = cell(at: point) else { return nil }
        let polygon = corners[cell]
        var inside = false
        for i in polygon.indices {
            let a = polygon[i], b = polygon[(i + 1) % polygon.count]
            if (a.y > point.y) != (b.y > point.y), point.x < a.x + (point.y - a.y) / (b.y - a.y) * (b.x - a.x) {
                inside.toggle()
            }
        }
        return inside ? cell : nil
    }

    /// The line end closest to a point off the board, if one is within reach.
    func lineEnd(near point: CGPoint, reach: CGFloat = 1.5) -> LineEnd? {
        let nearest = lineEnds.min {
            hypot($0.anchor.x - point.x, $0.anchor.y - point.y) < hypot($1.anchor.x - point.x, $1.anchor.y - point.y)
        }
        guard let nearest, hypot(nearest.anchor.x - point.x, nearest.anchor.y - point.y) <= reach else { return nil }
        return nearest
    }

    /// The two end cells of a line.
    func ends(of unit: UnitRef) -> [Int] {
        lineEnds.filter { $0.unit == unit }.map(\.cell)
    }
}
