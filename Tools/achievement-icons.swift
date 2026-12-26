// Draws the Game Center achievement pictures, one per pack, in the paper-and-ink look of
// the app icon.
//
//   swift Tools/achievement-icons.swift store-assets/game-center
//
// Each picture is 1024 x 1024 with no transparency. Game Center shows it in a circle, so
// everything that matters stays well inside the middle.
import AppKit
import CoreGraphics

let side: CGFloat = 1024
let centre = CGPoint(x: side / 2, y: side / 2)
let paper: UInt32 = 0xF3ECDF, ink: UInt32 = 0x2B2620
let salmon: UInt32 = 0xDC917B, gold: UInt32 = 0xE5BB69, sage: UInt32 = 0xAABB8B, teal: UInt32 = 0x7FA9A4
let blue: UInt32 = 0x8BA5C6, lilac: UInt32 = 0xB296BA, rose: UInt32 = 0xE4ABA8, sand: UInt32 = 0xCFBD9C
let heavy: CGFloat = 28

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// A new picture filled with paper, with its origin at the top left.
func canvas() -> CGContext {
    let context = CGContext(
        data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.translateBy(x: 0, y: side)
    context.scaleBy(x: 1, y: -1)
    context.setFillColor(color(paper))
    context.fill(CGRect(x: 0, y: 0, width: side, height: side))
    context.setLineJoin(.round)
    context.setLineCap(.round)
    return context
}

func save(_ context: CGContext, _ name: String, in folder: URL) throws {
    let data = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    try data.write(to: folder.appendingPathComponent("\(name).png"))
}

/// The crown of the app, drawn on its 24-unit grid.
func crown(_ context: CGContext, at point: CGPoint, width: CGFloat, _ hex: UInt32) {
    let unit = width / 24
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: point.x + (x - 12) * unit, y: point.y + (y - 12.6) * unit)
    }
    context.beginPath()
    context.move(to: p(3, 17.5))
    for corner in [p(1.8, 7.2), p(7.6, 11.6), p(12, 3.6), p(16.4, 11.6), p(22.2, 7.2), p(21, 17.5)] {
        context.addLine(to: corner)
    }
    context.closePath()
    context.addRect(CGRect(origin: p(4, 19.2), size: CGSize(width: 16 * unit, height: 2.4 * unit)))
    context.setFillColor(color(hex))
    context.fillPath()
}

/// A disc with an ink outline and a crown on it.
func medallion(_ context: CGContext, at point: CGPoint, radius: CGFloat, fill: UInt32, crown crownColor: UInt32) {
    let box = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
    context.setFillColor(color(fill))
    context.fillEllipse(in: box)
    context.setStrokeColor(color(ink))
    context.setLineWidth(heavy)
    context.strokeEllipse(in: box)
    crown(context, at: point, width: radius * 1.36, crownColor)
}

func hexagon(at point: CGPoint, radius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    for corner in 0..<6 {
        let angle = CGFloat.pi / 180 * CGFloat(60 * corner + 30)
        let at = CGPoint(x: point.x + radius * cos(angle), y: point.y + radius * sin(angle))
        corner == 0 ? path.move(to: at) : path.addLine(to: at)
    }
    path.closeSubpath()
    return path
}

/// A board of square cells. Each number in the map is a region; -1 leaves the cell out.
/// Cells of one region are parted by a fine line, regions by a heavy one.
func board(_ context: CGContext, _ map: [[Int]], cell: CGFloat, colors: [UInt32]) {
    let rows = map.count, columns = map[0].count
    let origin = CGPoint(x: centre.x - CGFloat(columns) * cell / 2, y: centre.y - CGFloat(rows) * cell / 2)
    func region(_ row: Int, _ column: Int) -> Int {
        row >= 0 && column >= 0 && row < rows && column < columns ? map[row][column] : -1
    }
    func corner(_ row: Int, _ column: Int) -> CGPoint {
        CGPoint(x: origin.x + CGFloat(column) * cell, y: origin.y + CGFloat(row) * cell)
    }
    for row in 0..<rows {
        for column in 0..<columns where map[row][column] >= 0 {
            context.setFillColor(color(colors[map[row][column] % colors.count]))
            context.fill(CGRect(origin: corner(row, column), size: CGSize(width: cell, height: cell)).insetBy(dx: -0.5, dy: -0.5))
        }
    }
    let fine = CGMutablePath(), border = CGMutablePath()
    for row in 0...rows {
        for column in 0...columns {
            // The edge above this cell, then the edge to its left.
            for (other, end) in [((row - 1, column), corner(row, column + 1)), ((row, column - 1), corner(row + 1, column))] {
                let here = region(row, column), there = region(other.0, other.1)
                guard here != there else { continue }
                border.move(to: corner(row, column))
                border.addLine(to: end)
            }
            for (other, end) in [((row - 1, column), corner(row, column + 1)), ((row, column - 1), corner(row + 1, column))] {
                let here = region(row, column), there = region(other.0, other.1)
                guard here == there, here >= 0 else { continue }
                fine.move(to: corner(row, column))
                fine.addLine(to: end)
            }
        }
    }
    context.addPath(fine)
    context.setStrokeColor(color(ink, alpha: 0.3))
    context.setLineWidth(8)
    context.strokePath()
    context.addPath(border)
    context.setStrokeColor(color(ink))
    context.setLineWidth(heavy)
    context.strokePath()
}

let folder = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

// First Steps: one square and one hexagon, the two kinds of board the pack introduces.
do {
    let context = canvas()
    context.setStrokeColor(color(ink))
    context.setLineWidth(heavy)
    let square = CGRect(x: 150, y: 312, width: 400, height: 400)
    context.setFillColor(color(salmon))
    context.fill(square)
    context.stroke(square)
    let hex = hexagon(at: CGPoint(x: 668, y: 512), radius: 245)
    context.addPath(hex)
    context.setFillColor(color(blue))
    context.fillPath()
    context.addPath(hex)
    context.strokePath()
    medallion(context, at: CGPoint(x: 505, y: 512), radius: 165, fill: paper, crown: ink)
    try save(context, "first-steps", in: folder)
}

// Honeycomb: seven hexagons, the queen in the middle one.
do {
    let context = canvas()
    let radius: CGFloat = 155, step = radius * 3.0.squareRoot()
    var cells: [(CGPoint, UInt32)] = [(centre, paper)]
    for (index, fill) in [salmon, gold, sage, teal, blue, lilac].enumerated() {
        let angle = CGFloat.pi / 180 * CGFloat(60 * index)
        cells.append((CGPoint(x: centre.x + step * cos(angle), y: centre.y + step * sin(angle)), fill))
    }
    for (point, fill) in cells {
        context.addPath(hexagon(at: point, radius: radius))
        context.setFillColor(color(fill))
        context.fillPath()
    }
    context.setStrokeColor(color(ink))
    context.setLineWidth(heavy)
    for (point, _) in cells {
        context.addPath(hexagon(at: point, radius: radius))
        context.strokePath()
    }
    crown(context, at: centre, width: 190, ink)
    try save(context, "honeycomb", in: folder)
}

// Patchwork: a small board of irregular patches around the queen's own cell.
do {
    let context = canvas()
    board(context, [
        [0, 0, 1],
        [2, 4, 1],
        [2, 3, 3],
    ], cell: 204, colors: [salmon, gold, teal, lilac, paper])
    crown(context, at: centre, width: 150, ink)
    try save(context, "patchwork", in: folder)
}

// Shapes: a plus sign, the shape the pack uses most.
do {
    let context = canvas()
    board(context, [
        [-1, 0, -1],
        [0, 0, 0],
        [-1, 0, -1],
    ], cell: 250, colors: [sage])
    medallion(context, at: centre, radius: 132, fill: paper, crown: ink)
    try save(context, "shapes", in: folder)
}

// Grand Boards: a large board, with the crown on a dark disc to mark the last pack.
do {
    let context = canvas()
    board(context, [
        [0, 0, 1, 1, 1],
        [0, 2, 2, 1, 3],
        [4, 2, 2, 3, 3],
        [4, 4, 5, 5, 3],
        [6, 6, 6, 5, 5],
    ], cell: 124, colors: [salmon, gold, sage, blue, lilac, rose, teal])
    medallion(context, at: centre, radius: 160, fill: ink, crown: paper)
    try save(context, "grand-boards", in: folder)
}

// Mosaic: a wall of small square tiles with the crown on the largest one.
do {
    let context = canvas()
    board(context, [
        [0, 1, 1, 2],
        [0, 6, 6, 2],
        [3, 6, 6, 4],
        [3, 5, 5, 4],
    ], cell: 156, colors: [teal, gold, salmon, blue, sage, rose, paper])
    crown(context, at: centre, width: 200, ink)
    try save(context, "mosaic", in: folder)
}

/// Hexagon cells filled, parted by heavy lines. Offsets are axial: (column, row).
func hexagons(_ context: CGContext, _ cells: [(q: Int, r: Int, fill: UInt32)], radius: CGFloat) {
    context.setStrokeColor(color(ink))
    context.setLineWidth(heavy)
    for cell in cells {
        let x = centre.x + radius * 3.0.squareRoot() * (CGFloat(cell.q) + CGFloat(cell.r) / 2)
        let path = hexagon(at: CGPoint(x: x, y: centre.y + radius * 1.5 * CGFloat(cell.r)), radius: radius)
        context.addPath(path)
        context.setFillColor(color(cell.fill))
        context.fillPath()
        context.addPath(path)
        context.strokePath()
    }
}

// Basalt: columns of rock seen from the front, each with a hexagon top, the crown on the tallest.
do {
    let context = canvas()
    let radius: CGFloat = 128, step = radius * 3.0.squareRoot()
    context.setLineWidth(heavy)
    context.setStrokeColor(color(ink))
    for (column, top, side, face) in [(-1, 470, blue, teal), (1, 540, lilac, rose), (0, 350, sand, paper)] as [(CGFloat, CGFloat, UInt32, UInt32)] {
        let x = centre.x + column * step
        let shaft = CGMutablePath()
        shaft.move(to: CGPoint(x: x - step / 2, y: top))
        shaft.addLine(to: CGPoint(x: x - step / 2, y: 770))
        shaft.addLine(to: CGPoint(x: x, y: 770 + radius / 2))
        shaft.addLine(to: CGPoint(x: x + step / 2, y: 770))
        shaft.addLine(to: CGPoint(x: x + step / 2, y: top))
        shaft.closeSubpath()
        context.addPath(shaft)
        context.setFillColor(color(side))
        context.fillPath()
        context.addPath(shaft)
        context.strokePath()
        context.move(to: CGPoint(x: x, y: top + radius))
        context.addLine(to: CGPoint(x: x, y: 770 + radius / 2))
        context.strokePath()
        let cap = hexagon(at: CGPoint(x: x, y: top), radius: radius)
        context.addPath(cap)
        context.setFillColor(color(face))
        context.fillPath()
        context.addPath(cap)
        context.strokePath()
    }
    crown(context, at: CGPoint(x: centre.x, y: 350), width: 150, ink)
    try save(context, "basalt", in: folder)
}

// Medley: squares and hexagons in turn around the crown.
do {
    let context = canvas()
    context.setStrokeColor(color(ink))
    context.setLineWidth(heavy)
    for (index, fill) in [salmon, blue, gold, lilac, sage, teal].enumerated() {
        let angle = CGFloat.pi / 180 * CGFloat(60 * index - 90)
        let at = CGPoint(x: centre.x + 285 * cos(angle), y: centre.y + 285 * sin(angle))
        let path = index % 2 == 0
            ? CGPath(rect: CGRect(x: at.x - 98, y: at.y - 98, width: 196, height: 196), transform: nil)
            : hexagon(at: at, radius: 120)
        context.addPath(path)
        context.setFillColor(color(fill))
        context.fillPath()
        context.addPath(path)
        context.strokePath()
    }
    crown(context, at: centre, width: 220, ink)
    try save(context, "medley", in: folder)
}

// Parquet: floor blocks laid in a basket weave, with the crown on a dark disc.
do {
    let context = canvas()
    board(context, [
        [0, 0, 1, 2],
        [3, 3, 1, 2],
        [4, 5, 6, 6],
        [4, 5, 7, 7],
    ], cell: 156, colors: [sand, salmon, gold, gold, salmon, sand, gold, sand])
    medallion(context, at: centre, radius: 150, fill: ink, crown: paper)
    try save(context, "parquet", in: folder)
}

// Snowflake: six arms of hexagons around the crown.
do {
    let context = canvas()
    var cells: [(q: Int, r: Int, fill: UInt32)] = [(0, 0, paper)]
    for (q, r) in [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)] {
        cells.append((q, r, blue))
        cells.append((2 * q, 2 * r, teal))
    }
    hexagons(context, cells, radius: 100)
    crown(context, at: centre, width: 124, ink)
    try save(context, "snowflake", in: folder)
}
