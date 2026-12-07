import SwiftUI
import PuzzleCore

/// What a board style needs in order to draw, the pieces several styles share, and the
/// styles that are drawn here rather than in `BoardCanvas`.
struct BoardPainter {
    let puzzle: Puzzle
    let geometry: BoardGeometry
    let fit: BoardGeometry.Fit
    let theme: Theme
    let size: CGSize
    let grain: Image
    /// The outline of every cell, in view points.
    let polygons: [Path]

    init(puzzle: Puzzle, geometry: BoardGeometry, fit: BoardGeometry.Fit, theme: Theme, size: CGSize, grain: Image) {
        self.puzzle = puzzle
        self.geometry = geometry
        self.fit = fit
        self.theme = theme
        self.size = size
        self.grain = grain
        polygons = geometry.corners.map { corners in
            var path = Path()
            path.addLines(corners.map(fit.point))
            path.closeSubpath()
            return path
        }
    }

    /// Points per cell width of a square board.
    var unit: CGFloat { fit.scale }

    // MARK: Shared pieces

    /// Every region as one outline, with the area it covers.
    func regionPaths() -> [(path: Path, box: CGRect)] {
        var paths = [Path](repeating: Path(), count: (puzzle.regions.max() ?? 0) + 1)
        for (cell, polygon) in polygons.enumerated() {
            paths[puzzle.regions[cell]].addPath(polygon)
        }
        return paths.map { ($0, $0.boundingRect) }
    }

    func edges(_ list: [BoardGeometry.Edge]) -> Path {
        var path = Path()
        for edge in list {
            path.move(to: fit.point(edge.a))
            path.addLine(to: fit.point(edge.b))
        }
        return path
    }

    /// Rubs specks out of everything drawn so far, so the page shows through like the tooth
    /// of a blackboard or of rough paper.
    func rubGrain(_ context: inout GraphicsContext, strength: Double) {
        var rubbed = context
        rubbed.blendMode = .destinationOut
        rubbed.opacity = strength
        rubbed.fill(Path(CGRect(origin: .zero, size: size)), with: .tiledImage(grain))
    }

    private func line(_ width: CGFloat, dash: [CGFloat] = []) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash)
    }

    /// Fills every cell with a flat color. The hairline in the same color closes the seams
    /// between neighbouring cells.
    private func fillCells(_ context: inout GraphicsContext, _ color: (Int) -> Color) {
        for (cell, path) in polygons.enumerated() {
            let color = color(puzzle.regions[cell])
            context.fill(path, with: .color(color))
            context.stroke(path, with: .color(color), lineWidth: 0.8)
        }
    }

    // MARK: Patterns

    /// Pale color with a texture of its own for every region, and paper-and-ink line work.
    func patterns(_ context: inout GraphicsContext) {
        fillCells(&context) { theme.cellFill($0).color }
        for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
            var clipped = context
            clipped.clip(to: shape.path)
            Texture.draw(
                region, in: shape.box, unit: unit, lineWidth: max(0.8, unit * 0.032),
                color: theme.region(region).darker(0.4).color.opacity(0.8), on: &clipped)
        }
        context.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.22)), style: line(max(0.6, unit * 0.018)))
        context.stroke(edges(geometry.borders), with: .color(theme.ink.color), style: line(max(2, unit * 0.07)))
    }

    // MARK: Night ink

    /// Flat, muted color with thin light lines: the paper look with the lamp turned off.
    func night(_ context: inout GraphicsContext) {
        fillCells(&context) { theme.region($0).color }
        context.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.14)), style: line(max(0.6, unit * 0.016)))
        context.stroke(edges(geometry.borders), with: .color(theme.ink.color.opacity(0.9)), style: line(max(1.5, unit * 0.05)))
    }

    // MARK: Atlas

    /// Regions as countries on an old map: a pale tint, with a stronger band of the same
    /// color run along the inside of each frontier.
    func atlas(_ context: inout GraphicsContext) {
        let borders = edges(geometry.borders)
        context.drawLayer { layer in
            fillCells(&layer) { theme.region($0).lighter(0.42).color }
            for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
                let base = theme.region(region)
                var band = layer
                band.clip(to: shape.path)
                band.stroke(borders, with: .color(base.color.opacity(0.8)), style: line(unit * 0.36))
                band.stroke(borders, with: .color(base.darker(0.25).color.opacity(0.85)), style: line(unit * 0.13))
            }
            rubGrain(&layer, strength: 0.14)
        }
        // A dotted graticule for the cells, and a fine pen line for the frontiers.
        context.stroke(
            edges(geometry.inner), with: .color(theme.ink.color.opacity(0.38)),
            style: StrokeStyle(lineWidth: max(0.6, unit * 0.014), lineCap: .butt, dash: [unit * 0.04, unit * 0.05]))
        context.stroke(borders, with: .color(theme.ink.color.opacity(0.9)), style: line(max(1, unit * 0.03)))
    }

    // MARK: Quilt

    /// Patches of woven cloth, puffed up between their seams and stitched along the inside
    /// of each edge.
    func quilt(_ context: inout GraphicsContext) {
        let borders = edges(geometry.borders)
        let regions = regionPaths()
        fillCells(&context) { theme.region($0).color }
        for (region, shape) in regions.enumerated() where !shape.path.isEmpty {
            let base = theme.region(region)
            var cloth = context
            cloth.clip(to: shape.path)
            // The weave: fine threads one way catch the light, the other way sit in shadow.
            let thread = max(0.5, unit * 0.022)
            cloth.stroke(Texture.lines(in: shape.box, angle: 0, spacing: unit * 0.06), with: .color(.white.opacity(0.14)), lineWidth: thread)
            cloth.stroke(Texture.lines(in: shape.box, angle: .pi / 2, spacing: unit * 0.06), with: .color(.black.opacity(0.07)), lineWidth: thread)
            // Some patches are cut from printed cloth.
            switch region % 4 {
            case 1:
                for angle in [0, CGFloat.pi / 2] {
                    cloth.stroke(Texture.lines(in: shape.box, angle: angle, spacing: unit * 0.25), with: .color(.white.opacity(0.17)), lineWidth: unit * 0.125)
                }
            case 3:
                cloth.stroke(Texture.lines(in: shape.box, angle: .pi / 2, spacing: unit * 0.125), with: .color(.white.opacity(0.3)), lineWidth: max(0.6, unit * 0.02))
            default:
                break
            }
            // Each patch sinks towards its seams.
            cloth.addFilter(.blur(radius: unit * 0.05))
            cloth.stroke(borders, with: .color(base.darker(0.5).color.opacity(0.55)), style: line(unit * 0.16))
        }
        context.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.12)), style: line(max(0.5, unit * 0.014)))
        context.stroke(borders, with: .color(theme.ink.color.opacity(0.6)), style: line(max(0.8, unit * 0.022)))

        // Stitches: a wide dashed line along the seams with its middle cut away again, which
        // leaves a row of short dashes a little way inside each patch.
        let inset = unit * 0.115, thickness = max(1, unit * 0.035)
        for (region, shape) in regions.enumerated() where !shape.path.isEmpty {
            context.drawLayer { layer in
                layer.clip(to: shape.path)
                layer.stroke(
                    borders, with: .color(theme.region(region).darker(0.52).color),
                    style: StrokeStyle(lineWidth: 2 * inset + thickness, lineCap: .butt, dash: [unit * 0.12, unit * 0.085], dashPhase: unit * 0.06))
                var cut = layer
                cut.blendMode = .destinationOut
                cut.stroke(borders, with: .color(.black), style: StrokeStyle(lineWidth: 2 * inset - thickness, lineCap: .butt))
            }
        }
    }

    // MARK: Neon

    /// Each region is a glass tube of its own color bent around the inside of its outline.
    func neon(_ context: inout GraphicsContext) {
        let borders = edges(geometry.borders)
        fillCells(&context) { theme.backgroundBottom.mixed(with: theme.region($0), 0.17).color }
        context.stroke(edges(geometry.inner), with: .color(.white.opacity(0.08)), style: line(max(0.5, unit * 0.012)))
        for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
            let base = theme.region(region)
            var tube = context
            tube.clip(to: shape.path)
            var glow = tube
            glow.addFilter(.blur(radius: unit * 0.07))
            glow.stroke(borders, with: .color(base.color.opacity(0.75)), style: line(unit * 0.36))
            tube.stroke(borders, with: .color(base.color), style: line(unit * 0.17))
            tube.stroke(borders, with: .color(base.lighter(0.6).color), style: line(unit * 0.1))
        }
        // The dark gap between one tube and the next.
        context.stroke(borders, with: .color(theme.backgroundBottom.color), style: line(max(1, unit * 0.045)))
    }

    // MARK: Risograph

    /// Flat inks printed one after another, each a little out of place, with halftone dots
    /// that grow down every region. The line work is the last ink and sits where it should.
    func riso(_ context: inout GraphicsContext) {
        let shift = unit * 0.06
        context.drawLayer { layer in
            for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
                var ink = layer
                if region.isMultiple(of: 2) {
                    ink.translateBy(x: shift, y: shift * 0.6)
                } else {
                    ink.translateBy(x: -shift * 0.5, y: -shift)
                }
                // Where two inks overlap they darken, as on the real machine.
                ink.blendMode = .multiply
                ink.fill(shape.path, with: .color(theme.cellFill(region).color))
                ink.clip(to: shape.path)
                var dots = Path()
                let spacing = unit * 0.105
                for point in Texture.points(in: shape.box, spacing: spacing, staggered: true) {
                    let depth = (point.y - shape.box.minY) / max(1, shape.box.height)
                    let radius = spacing * (0.13 + 0.25 * depth)
                    dots.addEllipse(in: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
                }
                ink.fill(dots, with: .color(theme.region(region).color.opacity(0.55)))
            }
            rubGrain(&layer, strength: 0.16)
        }
        context.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.22)), style: line(max(0.6, unit * 0.016)))
        context.stroke(edges(geometry.borders), with: .color(theme.ink.color), style: line(max(1.5, unit * 0.05)))
    }

    // MARK: Blueprint

    /// A drawing-office print: every region a shade of the same blue, told apart by its
    /// hatching, with white line work.
    func blueprint(_ context: inout GraphicsContext) {
        fillCells(&context) { theme.region($0).color }
        for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
            var clipped = context
            clipped.clip(to: shape.path)
            Texture.draw(
                region, in: shape.box, unit: unit, lineWidth: max(0.7, unit * 0.026),
                color: .white.opacity(0.4), on: &clipped)
        }
        context.stroke(
            edges(geometry.inner), with: .color(theme.ink.color.opacity(0.45)),
            style: StrokeStyle(lineWidth: max(0.5, unit * 0.014), lineCap: .butt, dash: [unit * 0.07, unit * 0.06]))
        context.stroke(
            edges(geometry.borders), with: .color(theme.ink.color),
            style: StrokeStyle(lineWidth: max(1.5, unit * 0.05), lineCap: .square, lineJoin: .miter))
    }

    // MARK: Pixel

    /// The board on a coarse grid, eight blocks to a square cell: a dark outline around each
    /// region, and every cell lit from the top left with a dithered shadow.
    func pixel(_ context: inout GraphicsContext) {
        let perUnit: CGFloat = 8
        let bounds = geometry.bounds
        let cols = max(1, Int((bounds.width * perUnit).rounded(.up)))
        let rows = max(1, Int((bounds.height * perUnit).rounded(.up)))

        // Which cell each block belongs to, or -1 outside the board.
        var owner = [Int](repeating: -1, count: cols * rows)
        for (cell, corners) in geometry.corners.enumerated() {
            let points = corners.map { CGPoint(x: ($0.x - bounds.minX) * perUnit, y: ($0.y - bounds.minY) * perUnit) }
            let xs = points.map(\.x), ys = points.map(\.y)
            let left = max(0, Int(xs.min()!)), right = min(cols, Int(xs.max()!.rounded(.up)))
            let top = max(0, Int(ys.min()!)), bottom = min(rows, Int(ys.max()!.rounded(.up)))
            for j in top..<max(top, bottom) {
                for i in left..<max(left, right) where Self.contains(points, CGPoint(x: CGFloat(i) + 0.5, y: CGFloat(j) + 0.5)) {
                    owner[j * cols + i] = cell
                }
            }
        }
        func cell(_ i: Int, _ j: Int) -> Int {
            i >= 0 && j >= 0 && i < cols && j < rows ? owner[j * cols + i] : -1
        }
        func region(_ i: Int, _ j: Int) -> Int {
            let cell = cell(i, j)
            return cell < 0 ? -1 : puzzle.regions[cell]
        }

        // Blocks on the edge of their region make the outline.
        let fine = puzzle.layout.kind == .hex
        var outline = [Bool](repeating: false, count: cols * rows)
        for j in 0..<rows {
            for i in 0..<cols where owner[j * cols + i] >= 0 {
                let here = region(i, j)
                /// On the small cells of a hexagon board only one of two neighbouring regions
                /// gives up its edge, which keeps the outline one block wide.
                func edge(_ other: Int) -> Bool {
                    other != here && (!fine || other < here)
                }
                outline[j * cols + i] = edge(region(i - 1, j)) || edge(region(i + 1, j))
                    || edge(region(i, j - 1)) || edge(region(i, j + 1))
            }
        }

        let block = unit / perUnit
        let origin = fit.point(bounds.origin)
        let outlineKey = -1
        var blocks: [Int: [CGRect]] = [:]
        for j in 0..<rows {
            for i in 0..<cols {
                let here = owner[j * cols + i]
                guard here >= 0 else { continue }
                /// True if the block that many steps away is outside this cell or on the outline.
                func wall(_ di: Int, _ dj: Int) -> Bool {
                    let other = cell(i + di, j + dj)
                    return other != here || outline[(j + dj) * cols + i + di]
                }
                let shade: Int
                if outline[j * cols + i] {
                    shade = -1
                } else if wall(0, -1) || wall(-1, 0) {
                    shade = 1
                } else if wall(0, 1) || wall(1, 0) {
                    shade = 2
                } else if !fine && (i + j).isMultiple(of: 2) && (wall(0, 2) || wall(2, 0)) {
                    shade = 2
                } else {
                    shade = 0
                }
                let key = shade < 0 ? outlineKey : puzzle.regions[here] * 3 + shade
                blocks[key, default: []].append(
                    CGRect(x: origin.x + CGFloat(i) * block, y: origin.y + CGFloat(j) * block, width: block, height: block))
            }
        }

        let dark = theme.backgroundBottom.darker(0.45)
        context.withCGContext { graphics in
            // Hard edges, and no hairlines between neighbouring blocks.
            graphics.setShouldAntialias(false)
            for (key, rects) in blocks {
                let color: RGB
                if key == outlineKey {
                    color = dark
                } else {
                    let base = theme.region(key / 3)
                    color = [base, base.lighter(0.3), base.darker(0.26)][key % 3]
                }
                graphics.setFillColor(color.cgColor)
                graphics.fill(rects)
            }
        }
    }

    // MARK: Blossom

    /// Soft garden colors with a small flower in most cells, set to one side of the middle so
    /// that it never sits under a mark.
    func blossom(_ context: inout GraphicsContext) {
        fillCells(&context) { theme.region($0).lighter(0.1).color }
        context.stroke(edges(geometry.inner), with: .color(.white.opacity(0.55)), style: line(max(0.6, unit * 0.02)))

        var petals = Path(), hearts = Path()
        for (cell, middle) in geometry.centers.enumerated() where Grain.noise(cell, 11) > 0.2 {
            let direction = 2 * CGFloat.pi * Grain.noise(cell, 12)
            let reach = unit * (0.33 + 0.03 * Grain.noise(cell, 13))
            let radius = unit * (0.08 + 0.03 * Grain.noise(cell, 14))
            let turn = 2 * CGFloat.pi * Grain.noise(cell, 15)
            let centre = fit.point(middle)
            let flower = CGPoint(x: centre.x + reach * cos(direction), y: centre.y + reach * sin(direction))
            for petal in 0..<5 {
                let angle = turn + CGFloat(petal) * 2 * .pi / 5
                let at = CGPoint(x: flower.x + radius * 0.56 * cos(angle), y: flower.y + radius * 0.56 * sin(angle))
                let size = radius * 0.5
                petals.addEllipse(in: CGRect(x: at.x - size, y: at.y - size, width: size * 2, height: size * 2))
            }
            let heart = radius * 0.3
            hearts.addEllipse(in: CGRect(x: flower.x - heart, y: flower.y - heart, width: heart * 2, height: heart * 2))
        }
        context.fill(petals, with: .color(.white.opacity(0.82)))
        context.fill(hearts, with: .color(RGB(0xFFC94D).color))

        context.stroke(edges(geometry.borders), with: .color(theme.ink.color), style: line(max(2, unit * 0.06)))
    }

    // MARK: Starlight

    /// Regions are clouds of colored light in a night sky, scattered with stars. Their
    /// borders are drawn as constellations: fine glowing lines with a star at every turn.
    func starlight(_ context: inout GraphicsContext) {
        let borders = edges(geometry.borders)
        let sky = theme.backgroundTop
        fillCells(&context) { theme.region($0).mixed(with: sky, 0.35).color }
        for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
            let base = theme.region(region)
            var cloud = context
            cloud.clip(to: shape.path)
            for blot in 0..<5 {
                let centre = CGPoint(
                    x: shape.box.minX + shape.box.width * Grain.noise(region * 17 + blot, 31),
                    y: shape.box.minY + shape.box.height * Grain.noise(region * 17 + blot, 32))
                let radius = unit * (0.9 + 1.3 * Grain.noise(region * 17 + blot, 33))
                let tint = blot.isMultiple(of: 2) ? base.lighter(0.3).color.opacity(0.5) : theme.backgroundBottom.color.opacity(0.5)
                cloud.fill(
                    Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
                    with: .radialGradient(Gradient(colors: [tint, tint.opacity(0)]), center: centre, startRadius: 0, endRadius: radius))
            }
        }
        context.stroke(edges(geometry.inner), with: .color(.white.opacity(0.08)), style: line(max(0.5, unit * 0.012)))

        // Stars keep to the outer part of each cell, clear of the marks in the middle.
        var faint = Path(), bright = Path()
        for (cell, middle) in geometry.centers.enumerated() {
            let centre = fit.point(middle)
            func place(_ seed: Int) -> CGPoint {
                let direction = 2 * CGFloat.pi * Grain.noise(cell * 7 + seed, 21)
                let reach = unit * (0.31 + 0.12 * Grain.noise(cell * 7 + seed, 22))
                return CGPoint(x: centre.x + reach * cos(direction), y: centre.y + reach * sin(direction))
            }
            for star in 0..<3 {
                let at = place(star)
                let radius = unit * (0.011 + 0.015 * Grain.noise(cell * 7 + star, 23))
                let dot = CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2)
                if star == 0 { bright.addEllipse(in: dot) } else { faint.addEllipse(in: dot) }
            }
            if Grain.noise(cell, 25) > 0.7 {
                // A four-pointed sparkle.
                let at = place(5), long = unit * (0.05 + 0.03 * Grain.noise(cell, 26)), short = long * 0.24
                for point in 0..<8 {
                    let angle = CGFloat(point) * .pi / 4, length = point.isMultiple(of: 2) ? long : short
                    let corner = CGPoint(x: at.x + length * cos(angle), y: at.y + length * sin(angle))
                    if point == 0 { bright.move(to: corner) } else { bright.addLine(to: corner) }
                }
                bright.closeSubpath()
            }
        }
        context.fill(faint, with: .color(.white.opacity(0.5)))
        context.fill(bright, with: .color(.white.opacity(0.9)))

        var glow = context
        glow.addFilter(.blur(radius: unit * 0.05))
        glow.stroke(borders, with: .color(theme.accent.color.opacity(0.6)), style: line(unit * 0.1))
        context.stroke(borders, with: .color(RGB(0xFFF6DC).color), style: line(max(1, unit * 0.03)))

        // A star where three borders meet, and on square boards wherever a border turns.
        // (On a hexagon board a border turns at every corner, which would be too many.)
        struct Corner: Hashable {
            let x: Int, y: Int
        }
        var meetings: [Corner: (point: CGPoint, ways: [CGPoint])] = [:]
        for edge in geometry.borders {
            for (from, to) in [(edge.a, edge.b), (edge.b, edge.a)] {
                let key = Corner(x: Int((from.x * 100).rounded()), y: Int((from.y * 100).rounded()))
                meetings[key, default: (from, [])].ways.append(CGPoint(x: to.x - from.x, y: to.y - from.y))
            }
        }
        let square = puzzle.layout.kind == .square
        var stars = Path()
        for meeting in meetings.values {
            let ways = meeting.ways
            let turns = ways.count == 2 && abs(ways[0].x * ways[1].y - ways[0].y * ways[1].x) > 0.01
            guard ways.count > 2 || (square && turns) else { continue }
            let at = fit.point(meeting.point), radius = unit * 0.05
            stars.addEllipse(in: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2))
        }
        var halo = context
        halo.addFilter(.blur(radius: unit * 0.04))
        halo.fill(stars, with: .color(theme.accent.color))
        context.fill(stars, with: .color(RGB(0xFFF6DC).color))
    }

    /// Whether a point is inside a convex polygon. A point on an edge counts as inside.
    private static func contains(_ polygon: [CGPoint], _ point: CGPoint) -> Bool {
        var side: CGFloat = 0
        for index in polygon.indices {
            let a = polygon[index], b = polygon[(index + 1) % polygon.count]
            let cross = (b.x - a.x) * (point.y - a.y) - (b.y - a.y) * (point.x - a.x)
            if cross == 0 { continue }
            if side == 0 {
                side = cross
            } else if (cross > 0) != (side > 0) {
                return false
            }
        }
        return true
    }
}

/// Sixteen textures that can be told apart without color: lines at different angles and
/// spacings, dots, rings, checks and so on. The first is plain. They are laid out from the
/// corner of the view, not of the region, so a texture runs unbroken across a region's cells.
enum Texture {
    static let count = 16

    static func draw(_ index: Int, in box: CGRect, unit: CGFloat, lineWidth: CGFloat, color: Color, on context: inout GraphicsContext) {
        let shading = GraphicsContext.Shading.color(color)
        func stroke(_ path: Path, _ width: CGFloat? = nil) {
            context.stroke(path, with: shading, style: StrokeStyle(lineWidth: width ?? lineWidth, lineCap: .round, lineJoin: .round))
        }
        func marks(spacing: CGFloat, _ add: (inout Path, CGPoint) -> Void) -> Path {
            var path = Path()
            for point in points(in: box, spacing: spacing, staggered: true) {
                add(&path, point)
            }
            return path
        }
        func circle(_ centre: CGPoint, _ radius: CGFloat) -> CGRect {
            CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
        }
        let quarter = CGFloat.pi / 4

        switch index % count {
        case 1:
            stroke(lines(in: box, angle: -quarter, spacing: unit * 0.19))
        case 2:
            context.fill(marks(spacing: unit * 0.2) { $0.addEllipse(in: circle($1, unit * 0.04)) }, with: shading)
        case 3:
            stroke(lines(in: box, angle: 0, spacing: unit * 0.17))
        case 4:
            stroke(lines(in: box, angle: quarter, spacing: unit * 0.24))
            stroke(lines(in: box, angle: -quarter, spacing: unit * 0.24))
        case 5:
            stroke(lines(in: box, angle: 2 * quarter, spacing: unit * 0.17))
        case 6:
            stroke(marks(spacing: unit * 0.3) { $0.addEllipse(in: circle($1, unit * 0.075)) })
        case 7:
            stroke(lines(in: box, angle: quarter, spacing: unit * 0.19))
        case 8:
            stroke(lines(in: box, angle: 0, spacing: unit * 0.25))
            stroke(lines(in: box, angle: 2 * quarter, spacing: unit * 0.25))
        case 9:
            // Zigzags.
            let step = unit * 0.11, height = unit * 0.055, rowGap = unit * 0.22
            var path = Path()
            var row = (box.minY / rowGap).rounded(.down)
            while row * rowGap <= box.maxY + height {
                var column = (box.minX / step).rounded(.down)
                path.move(to: CGPoint(x: column * step, y: row * rowGap + (Int(column).isMultiple(of: 2) ? height : -height)))
                while column * step <= box.maxX {
                    column += 1
                    path.addLine(to: CGPoint(x: column * step, y: row * rowGap + (Int(column).isMultiple(of: 2) ? height : -height)))
                }
                row += 1
            }
            stroke(path)
        case 10:
            // Checks.
            let side = unit * 0.125
            var path = Path()
            var row = (box.minY / side).rounded(.down)
            while row * side <= box.maxY {
                var column = (box.minX / side).rounded(.down)
                while column * side <= box.maxX {
                    if (Int(row) + Int(column)).isMultiple(of: 2) {
                        path.addRect(CGRect(x: column * side, y: row * side, width: side, height: side))
                    }
                    column += 1
                }
                row += 1
            }
            context.fill(path, with: shading)
        case 11:
            let arm = unit * 0.065
            stroke(marks(spacing: unit * 0.3) { path, centre in
                path.move(to: CGPoint(x: centre.x - arm, y: centre.y))
                path.addLine(to: CGPoint(x: centre.x + arm, y: centre.y))
                path.move(to: CGPoint(x: centre.x, y: centre.y - arm))
                path.addLine(to: CGPoint(x: centre.x, y: centre.y + arm))
            })
        case 12:
            stroke(lines(in: box, angle: -quarter, spacing: unit * 0.095), lineWidth * 0.75)
        case 13:
            let half = unit * 0.075
            stroke(marks(spacing: unit * 0.26) { path, centre in
                path.move(to: CGPoint(x: centre.x - half, y: centre.y))
                path.addLine(to: CGPoint(x: centre.x + half, y: centre.y))
            })
        case 14:
            let reach = unit * 0.075
            context.fill(marks(spacing: unit * 0.3) { path, centre in
                path.move(to: CGPoint(x: centre.x, y: centre.y - reach))
                path.addLine(to: CGPoint(x: centre.x + reach, y: centre.y + reach * 0.8))
                path.addLine(to: CGPoint(x: centre.x - reach, y: centre.y + reach * 0.8))
                path.closeSubpath()
            }, with: shading)
        case 15:
            stroke(lines(in: box, angle: 0, spacing: unit * 0.3), unit * 0.11)
        default:
            break
        }
    }

    /// Parallel lines covering a box. An angle of zero is horizontal.
    static func lines(in box: CGRect, angle: CGFloat, spacing: CGFloat) -> Path {
        let along = CGPoint(x: cos(angle), y: sin(angle)), across = CGPoint(x: -sin(angle), y: cos(angle))
        let corners = [
            CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.minY),
            CGPoint(x: box.maxX, y: box.maxY), CGPoint(x: box.minX, y: box.maxY),
        ]
        let reach = corners.map { $0.x * along.x + $0.y * along.y }
        let offsets = corners.map { $0.x * across.x + $0.y * across.y }
        guard spacing > 0, let from = reach.min(), let to = reach.max(), let first = offsets.min(), let last = offsets.max() else { return Path() }
        var path = Path()
        var step = (first / spacing).rounded(.down)
        while step * spacing <= last {
            let offset = step * spacing
            path.move(to: CGPoint(x: across.x * offset + along.x * from, y: across.y * offset + along.y * from))
            path.addLine(to: CGPoint(x: across.x * offset + along.x * to, y: across.y * offset + along.y * to))
            step += 1
        }
        return path
    }

    /// Evenly spread points covering a box. Staggered rows sit closer, each shifted half a step.
    static func points(in box: CGRect, spacing: CGFloat, staggered: Bool) -> [CGPoint] {
        guard spacing > 0 else { return [] }
        let rowGap = staggered ? spacing * 0.866 : spacing
        var result: [CGPoint] = []
        var row = (box.minY / rowGap).rounded(.down)
        while row * rowGap <= box.maxY + rowGap {
            let shift = staggered && !Int(row).isMultiple(of: 2) ? spacing / 2 : 0
            var column = ((box.minX - shift) / spacing).rounded(.down)
            while column * spacing + shift <= box.maxX + spacing {
                result.append(CGPoint(x: column * spacing + shift, y: row * rowGap))
                column += 1
            }
            row += 1
        }
        return result
    }
}
