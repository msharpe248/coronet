import SwiftUI

// The Cats, Dogs and Llamas themes: how their boards are drawn. Their queens are in AnimalQueen.

extension BoardPainter {
    private func circle(_ centre: CGPoint, _ radius: CGFloat) -> CGRect {
        CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
    }

    /// Calls `draw` for a share of the cells with a spot towards one corner, clear of the marks
    /// and of the borders, and an angle and a number from 0 to 1 to vary the drawing with.
    /// `suits` can turn down corners, given as offsets from the middle.
    private func scatter(
        _ share: CGFloat, seed: Int, suits: (CGVector) -> Bool = { _ in true }, _ draw: (_ at: CGPoint, _ angle: CGFloat, _ pick: CGFloat) -> Void
    ) {
        for (cell, middle) in geometry.centers.enumerated() where Grain.noise(cell, seed) < share {
            let corners = geometry.corners[cell].filter { suits(CGVector(dx: $0.x - middle.x, dy: $0.y - middle.y)) }
            let corner = corners[Int(Grain.noise(cell, seed + 1) * CGFloat(corners.count)) % corners.count]
            draw(
                fit.point(CGPoint(x: middle.x + (corner.x - middle.x) * 0.61, y: middle.y + (corner.y - middle.y) * 0.61)),
                (Grain.noise(cell, seed + 2) - 0.5) * 1.8, Grain.noise(cell, seed + 3))
        }
    }

    /// A drawing made around the origin, turned and moved into place.
    private func placed(_ path: Path, at point: CGPoint, angle: CGFloat) -> Path {
        path.applying(CGAffineTransform(translationX: point.x, y: point.y).rotated(by: angle))
    }

    /// A paw print: one pad and four toes.
    private func paw(_ radius: CGFloat) -> Path {
        var path = Path()
        path.addEllipse(in: CGRect(x: -radius * 0.58, y: -radius * 0.12, width: radius * 1.16, height: radius * 0.92))
        for (x, y) in [(-0.72, -0.24), (-0.27, -0.66), (0.27, -0.66), (0.72, -0.24)] {
            path.addEllipse(in: CGRect(x: (x - 0.21) * radius, y: (y - 0.27) * radius, width: radius * 0.42, height: radius * 0.54))
        }
        return path
    }

    // MARK: Cats

    /// Coats with faint tabby stripes, and paw prints, fish and balls of yarn left about.
    func cats(_ context: inout GraphicsContext) {
        fillCells(&context) { theme.region($0).color }
        for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
            var coat = context
            coat.clip(to: shape.path)
            var stripes = Path()
            var y = shape.box.minY + unit * 0.12, row = 0
            while y < shape.box.maxY + unit * 0.2 {
                var x = shape.box.minX - unit * Grain.noise(region, row)
                while x < shape.box.maxX {
                    let length = unit * (0.35 + 0.4 * Grain.noise(row, Int(x)))
                    stripes.move(to: CGPoint(x: x, y: y))
                    stripes.addQuadCurve(
                        to: CGPoint(x: x + length, y: y), control: CGPoint(x: x + length / 2, y: y + unit * 0.13))
                    x += length + unit * 0.2
                }
                y += unit * 0.27
                row += 1
            }
            coat.stroke(stripes, with: .color(theme.region(region).darker(0.35).color.opacity(0.2)), style: line(unit * 0.075))
        }
        context.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.2)), style: line(max(0.6, unit * 0.018)))

        let radius = unit * 0.115, fine = line(max(0.5, unit * 0.014))
        let ink = theme.ink.color
        scatter(0.62, seed: 31) { at, angle, pick in
            if pick < 0.5 {
                context.fill(placed(paw(radius), at: at, angle: angle), with: .color(.white.opacity(0.85)))
            } else if pick < 0.75 {
                var yarn = Path(), strands = Path()
                yarn.addEllipse(in: circle(.zero, radius * 0.86))
                for bend in [-0.62, 0, 0.62] as [CGFloat] {
                    strands.move(to: CGPoint(x: -radius * 0.66, y: radius * (bend * 0.62 - 0.1)))
                    strands.addQuadCurve(
                        to: CGPoint(x: radius * 0.66, y: radius * (bend * 0.62 - 0.1)), control: CGPoint(x: 0, y: radius * (bend + 0.45)))
                }
                strands.move(to: CGPoint(x: radius * 0.5, y: radius * 0.7))
                strands.addQuadCurve(to: CGPoint(x: radius * 1.35, y: radius * 0.75), control: CGPoint(x: radius, y: radius * 1.15))
                context.fill(placed(yarn, at: at, angle: angle), with: .color(RGB(0xE4576B).color))
                context.stroke(placed(yarn, at: at, angle: angle), with: .color(ink.opacity(0.7)), style: fine)
                context.stroke(placed(strands, at: at, angle: angle), with: .color(ink.opacity(0.7)), style: fine)
            } else {
                var fish = Path()
                fish.move(to: CGPoint(x: -radius * 1.05, y: 0))
                fish.addQuadCurve(to: CGPoint(x: radius * 0.5, y: 0), control: CGPoint(x: -radius * 0.3, y: -radius * 1.15))
                fish.addLine(to: CGPoint(x: radius * 1.1, y: -radius * 0.52))
                fish.addLine(to: CGPoint(x: radius * 1.1, y: radius * 0.52))
                fish.addLine(to: CGPoint(x: radius * 0.5, y: 0))
                fish.addQuadCurve(to: CGPoint(x: -radius * 1.05, y: 0), control: CGPoint(x: -radius * 0.3, y: radius * 1.15))
                fish.closeSubpath()
                let eye = Path(ellipseIn: circle(CGPoint(x: -radius * 0.55, y: -radius * 0.1), radius * 0.13))
                context.fill(placed(fish, at: at, angle: angle * 0.6), with: .color(RGB(0x5C9CC4).color))
                context.stroke(placed(fish, at: at, angle: angle * 0.6), with: .color(ink.opacity(0.7)), style: fine)
                context.fill(placed(eye, at: at, angle: angle * 0.6), with: .color(ink))
            }
        }
        context.stroke(edges(geometry.borders), with: .color(ink), style: line(max(2, unit * 0.065)))
    }

    // MARK: Dogs

    /// Spotted coats, bones and tennis balls, with a stitched leather leash along the borders.
    func dogs(_ context: inout GraphicsContext) {
        fillCells(&context) { theme.region($0).color }
        for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
            var coat = context
            coat.clip(to: shape.path)
            var spots = Path()
            for (index, point) in Texture.points(in: shape.box, spacing: unit * 0.62, staggered: true).enumerated() {
                let key = region * 101 + index
                let at = CGPoint(
                    x: point.x + unit * 0.36 * (Grain.noise(key, 1) - 0.5), y: point.y + unit * 0.36 * (Grain.noise(key, 2) - 0.5))
                let wide = unit * (0.08 + 0.12 * Grain.noise(key, 3)), tall = wide * (0.65 + 0.35 * Grain.noise(key, 4))
                spots.addPath(placed(
                    Path(ellipseIn: CGRect(x: -wide, y: -tall, width: wide * 2, height: tall * 2)), at: at,
                    angle: .pi * Grain.noise(key, 5)))
            }
            coat.fill(spots, with: .color(theme.region(region).darker(0.4).color.opacity(0.17)))
        }
        context.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.22)), style: line(max(0.6, unit * 0.018)))

        let radius = unit * 0.12, fine = line(max(0.5, unit * 0.015))
        let ink = theme.ink.color
        scatter(0.6, seed: 51) { at, angle, pick in
            if pick < 0.42 {
                var bone = Path(CGRect(x: -radius * 0.7, y: -radius * 0.24, width: radius * 1.4, height: radius * 0.48))
                for (x, y) in [(-0.78, -0.27), (-0.78, 0.27), (0.78, -0.27), (0.78, 0.27)] as [(CGFloat, CGFloat)] {
                    bone = bone.union(Path(ellipseIn: circle(CGPoint(x: x * radius, y: y * radius), radius * 0.36)))
                }
                let shape = placed(bone, at: at, angle: angle)
                context.fill(shape, with: .color(RGB(0xFFFBF2).color))
                context.stroke(shape, with: .color(ink.opacity(0.75)), style: fine)
            } else if pick < 0.68 {
                let ball = placed(Path(ellipseIn: circle(.zero, radius * 0.84)), at: at, angle: 0)
                var seams = Path()
                for side in [-1, 1] as [CGFloat] {
                    seams.move(to: CGPoint(x: side * radius * 0.5, y: -radius * 0.66))
                    seams.addQuadCurve(to: CGPoint(x: side * radius * 0.5, y: radius * 0.66), control: CGPoint(x: -side * radius * 0.12, y: 0))
                }
                context.fill(ball, with: .color(RGB(0xD3EC3C).color))
                context.stroke(placed(seams, at: at, angle: angle), with: .color(.white), style: line(max(0.6, unit * 0.02)))
                context.stroke(ball, with: .color(ink.opacity(0.75)), style: fine)
            } else {
                context.fill(placed(paw(radius), at: at, angle: angle), with: .color(ink.opacity(0.42)))
            }
        }
        let borders = edges(geometry.borders)
        context.stroke(borders, with: .color(ink), style: line(max(2.4, unit * 0.105)))
        context.stroke(
            borders, with: .color(RGB(0xF3D9A8).color.opacity(0.95)),
            style: StrokeStyle(lineWidth: max(0.6, unit * 0.02), lineCap: .butt, dash: [unit * 0.075, unit * 0.05]))
    }

    // MARK: Llamas

    /// Curly wool with woven diamonds, pompoms and cactuses left about. Nothing in it runs in
    /// a line, which on a hexagon board would hide the shape of the cells.
    func llamas(_ context: inout GraphicsContext) {
        fillCells(&context) { theme.region($0).color }
        for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
            var wool = context
            wool.clip(to: shape.path)
            var curls = Path()
            for (index, point) in Texture.points(in: shape.box, spacing: unit * 0.36, staggered: true).enumerated() {
                let key = region * 211 + index
                let at = CGPoint(
                    x: point.x + unit * 0.2 * (Grain.noise(key, 1) - 0.5), y: point.y + unit * 0.2 * (Grain.noise(key, 2) - 0.5))
                let radius = unit * (0.06 + 0.04 * Grain.noise(key, 3)), start = 360 * Grain.noise(key, 4)
                // Without the move, each arc would be joined to the one before.
                curls.move(to: CGPoint(x: at.x + radius * cos(start * .pi / 180), y: at.y + radius * sin(start * .pi / 180)))
                curls.addArc(center: at, radius: radius, startAngle: .degrees(start), endAngle: .degrees(start + 230), clockwise: false)
            }
            wool.stroke(curls, with: .color(theme.region(region).darker(0.35).color.opacity(0.2)), style: line(unit * 0.035))
        }
        context.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.22)), style: line(max(0.6, unit * 0.018)))

        let radius = unit * 0.115, fine = line(max(0.5, unit * 0.014))
        let ink = theme.ink.color
        // Only above the llama's back and in front of its legs, where it does not reach.
        scatter(0.5, seed: 74, suits: { $0.dx * $0.dy < -0.01 }) { at, angle, pick in
            if pick < 0.4 {
                // A woven diamond in three colors.
                func diamond(_ size: CGFloat) -> Path {
                    var path = Path()
                    path.addLines([CGPoint(x: 0, y: -size), CGPoint(x: size, y: 0), CGPoint(x: 0, y: size), CGPoint(x: -size, y: 0)])
                    path.closeSubpath()
                    return placed(path, at: at, angle: 0)
                }
                context.fill(diamond(radius), with: .color(RGB(0xFFF6E3).color))
                context.stroke(diamond(radius), with: .color(ink.opacity(0.7)), style: fine)
                context.fill(diamond(radius * 0.62), with: .color(RGB(0xD6408A).color))
                context.fill(diamond(radius * 0.28), with: .color(RGB(0xFFD25A).color))
            } else if pick < 0.72 {
                var tuft = Path(ellipseIn: circle(.zero, radius * 0.6))
                for lobe in 0..<9 {
                    let turn = CGFloat(lobe) * 2 * .pi / 9
                    tuft = tuft.union(Path(ellipseIn: circle(CGPoint(x: radius * 0.56 * cos(turn), y: radius * 0.56 * sin(turn)), radius * 0.32)))
                }
                let color: UInt32 = pick < 0.56 ? 0xFFC93C : 0xFF8FBC
                context.fill(placed(tuft, at: at, angle: angle), with: .color(RGB(color).color))
                context.stroke(placed(tuft, at: at, angle: angle), with: .color(ink.opacity(0.7)), style: fine)
            } else {
                func bar(_ x: CGFloat, _ y: CGFloat, _ wide: CGFloat, _ tall: CGFloat) -> Path {
                    Path(roundedRect: CGRect(x: x * radius, y: y * radius, width: wide * radius, height: tall * radius),
                         cornerRadius: min(wide, tall) * radius / 2)
                }
                let cactus = bar(-0.24, -1.05, 0.48, 2.1)
                    .union(bar(-0.86, -0.5, 0.36, 0.86)).union(bar(-0.86, 0.02, 0.9, 0.36))
                    .union(bar(0.5, -0.72, 0.36, 0.84)).union(bar(-0.04, -0.2, 0.9, 0.36))
                context.fill(placed(cactus, at: at, angle: 0), with: .color(RGB(0x3F9B62).color))
                context.stroke(placed(cactus, at: at, angle: 0), with: .color(ink.opacity(0.7)), style: fine)
            }
        }
        context.stroke(edges(geometry.borders), with: .color(ink), style: line(max(2, unit * 0.068)))
    }
}
