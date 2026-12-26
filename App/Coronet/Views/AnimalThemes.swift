import SwiftUI

// The Cats, Dogs and Llamas themes: how their boards are drawn, and the crowned heads that
// stand in for the plain crown.

extension BoardPainter {
    private func circle(_ centre: CGPoint, _ radius: CGFloat) -> CGRect {
        CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
    }

    /// Calls `draw` for a share of the cells with a spot towards one corner, clear of the marks
    /// and of the borders, and an angle and a number from 0 to 1 to vary the drawing with.
    private func scatter(_ share: CGFloat, seed: Int, _ draw: (_ at: CGPoint, _ angle: CGFloat, _ pick: CGFloat) -> Void) {
        for (cell, middle) in geometry.centers.enumerated() where Grain.noise(cell, seed) < share {
            let corners = geometry.corners[cell]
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

    /// Bright woven wool: a band of diamonds between every two rows, and a pompom wherever
    /// three regions meet.
    func llamas(_ context: inout GraphicsContext) {
        fillCells(&context) { theme.region($0).color }
        // The bands run midway between the rows of cells, so the marks sit on plain cloth.
        let rows = Set(geometry.centers.map { ($0.y * 1000).rounded() / 1000 }).sorted()
        let gap = rows.count > 1 ? rows[1] - rows[0] : 1
        let bands = rows.map { $0 - gap / 2 } + [(rows.last ?? 0) + gap / 2]
        let high = unit * 0.1, step = unit / 8
        for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
            let base = theme.region(region)
            var cloth = context
            cloth.clip(to: shape.path)
            var threads = Path()
            var y = shape.box.minY
            while y < shape.box.maxY {
                threads.move(to: CGPoint(x: shape.box.minX, y: y))
                threads.addLine(to: CGPoint(x: shape.box.maxX, y: y))
                y += max(2, unit * 0.055)
            }
            cloth.stroke(threads, with: .color(base.darker(0.4).color.opacity(0.13)), lineWidth: max(0.5, unit * 0.018))
            for band in bands {
                let y = fit.point(CGPoint(x: 0, y: band)).y
                guard y > shape.box.minY - high * 2, y < shape.box.maxY + high * 2 else { continue }
                cloth.fill(
                    Path(CGRect(x: shape.box.minX, y: y - high * 1.35, width: shape.box.width, height: high * 2.7)),
                    with: .color(base.darker(0.24).color))
                var diamonds = Path()
                var x = (shape.box.minX / (step * 2)).rounded(.down) * step * 2
                while x < shape.box.maxX + step {
                    diamonds.move(to: CGPoint(x: x - step * 0.8, y: y))
                    diamonds.addLine(to: CGPoint(x: x, y: y - high))
                    diamonds.addLine(to: CGPoint(x: x + step * 0.8, y: y))
                    diamonds.addLine(to: CGPoint(x: x, y: y + high))
                    diamonds.closeSubpath()
                    x += step * 2
                }
                cloth.fill(diamonds, with: .color(base.lighter(0.55).color))
            }
        }
        context.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.28)), style: line(max(0.6, unit * 0.018)))
        context.stroke(edges(geometry.borders), with: .color(theme.ink.color), style: line(max(2, unit * 0.07)))

        // A corner where three or more borders come together.
        var meetings: [SIMD2<Int>: (count: Int, at: CGPoint)] = [:]
        for edge in geometry.borders {
            for end in [edge.a, edge.b] {
                let key = SIMD2(Int((end.x * 100).rounded()), Int((end.y * 100).rounded()))
                meetings[key, default: (0, end)].count += 1
            }
        }
        let wool: [UInt32] = [0xFFF4E0, 0xFFC93C, 0xFF7FB2, 0x5FD6CF]
        for (key, corner) in meetings where corner.count >= 3 {
            // Small enough to stay inside the margin around the board.
            let at = fit.point(corner.at), radius = min(unit * 0.095, 4.6)
            var tuft = Path()
            for lobe in 0..<9 {
                let angle = CGFloat(lobe) * 2 * .pi / 9
                tuft.addEllipse(in: circle(CGPoint(x: at.x + radius * 0.68 * cos(angle), y: at.y + radius * 0.68 * sin(angle)), radius * 0.42))
            }
            tuft.addEllipse(in: circle(at, radius * 0.75))
            context.stroke(tuft, with: .color(theme.ink.color), lineWidth: max(1, unit * 0.035))
            context.fill(tuft, with: .color(RGB(wool[Int(Grain.noise(key.x, key.y) * 4) % 4]).color))
        }
    }
}

// MARK: - Queens

/// The head of a cat, a dog or a llama, wearing the crown. Drawn on a 24-unit grid.
struct AnimalQueen: View {
    enum Kind { case cat, dog, llama }

    let kind: Kind
    let ink: Color
    /// The color of the face and of the edge that lifts the head off the board.
    let pale: Color
    /// One color for head and crown, for a queen that breaks a rule.
    var alarm: Color?

    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 26
            context.translateBy(x: size.width / 2 - 12 * unit, y: size.height / 2 - 12 * unit)
            context.scaleBy(x: unit, y: unit)
            let ink = alarm ?? ink
            let round = StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round)
            func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
            }

            // The llama's crown is smaller, to sit between its ears.
            let crown = CrownShape().path(in: kind == .llama
                ? CGRect(x: 7.8, y: -0.9, width: 8.4, height: 8.4) : CGRect(x: 6.9, y: -1.6, width: 10.2, height: 10.2))
            let head = switch kind {
            case .cat: Self.cat
            case .dog: Self.dog
            case .llama: Self.llama
            }
            var edge = round
            edge.lineWidth = 2.6
            context.stroke(head, with: .color(pale), style: edge)
            context.stroke(crown, with: .color(pale), style: edge)
            // The llama is cream wool drawn in outline; the others are dark with pale features.
            let woolly = kind == .llama && alarm == nil
            if woolly {
                context.stroke(head, with: .color(ink), lineWidth: 1.9)
            }
            context.fill(head, with: .color(woolly ? RGB(0xFFF3DC).color : ink))

            switch kind {
            case .cat:
                context.fill(ellipse(8.3, 14.6, 1.75, 2.1), with: .color(pale))
                context.fill(ellipse(15.7, 14.6, 1.75, 2.1), with: .color(pale))
                context.fill(ellipse(8.3, 14.6, 0.6, 1.75), with: .color(ink))
                context.fill(ellipse(15.7, 14.6, 0.6, 1.75), with: .color(ink))
                var face = Path()
                face.addLines([CGPoint(x: 10.9, y: 17.7), CGPoint(x: 13.1, y: 17.7), CGPoint(x: 12, y: 19)])
                face.closeSubpath()
                context.fill(face, with: .color(pale))
                var whiskers = Path()
                for side in [-1, 1] as [CGFloat] {
                    for (y, end) in [(17.6, 16.8), (19.2, 19.8)] as [(CGFloat, CGFloat)] {
                        whiskers.move(to: CGPoint(x: 12 + side * 4, y: y))
                        whiskers.addLine(to: CGPoint(x: 12 + side * 7.4, y: end))
                    }
                }
                var thin = round
                thin.lineWidth = 0.6
                context.stroke(whiskers, with: .color(pale), style: thin)
            case .dog:
                // Pale seams part the ears from the face.
                var seams = Path()
                seams.move(to: CGPoint(x: 6.9, y: 9.4))
                seams.addQuadCurve(to: CGPoint(x: 6.2, y: 18.2), control: CGPoint(x: 7.4, y: 14))
                seams.move(to: CGPoint(x: 17.1, y: 9.4))
                seams.addQuadCurve(to: CGPoint(x: 17.8, y: 18.2), control: CGPoint(x: 16.6, y: 14))
                context.stroke(seams, with: .color(pale), style: round)
                context.fill(ellipse(9.5, 13.4, 1.15, 1.35), with: .color(pale))
                context.fill(ellipse(14.5, 13.4, 1.15, 1.35), with: .color(pale))
                context.fill(ellipse(12, 19, 3.7, 3.1), with: .color(pale))
                context.fill(ellipse(12, 17.6, 1.75, 1.2), with: .color(ink))
                var mouth = Path()
                mouth.move(to: CGPoint(x: 12, y: 18.4))
                mouth.addLine(to: CGPoint(x: 12, y: 20.2))
                context.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 0.7, lineCap: .round))
            case .llama:
                let features = woolly ? ink : pale
                context.fill(ellipse(9.6, 12.2, 0.95, 1.2), with: .color(features))
                context.fill(ellipse(14.4, 12.2, 0.95, 1.2), with: .color(features))
                if woolly {
                    context.fill(ellipse(12, 15.6, 2.7, 2.2), with: .color(RGB(0xE9C79C).color))
                }
                var nose = Path()
                nose.move(to: CGPoint(x: 10.9, y: 14.7))
                nose.addLine(to: CGPoint(x: 12, y: 15.6))
                nose.addLine(to: CGPoint(x: 13.1, y: 14.7))
                nose.move(to: CGPoint(x: 12, y: 15.6))
                nose.addLine(to: CGPoint(x: 12, y: 16.8))
                context.stroke(nose, with: .color(features), style: StrokeStyle(lineWidth: 0.85, lineCap: .round, lineJoin: .round))
                // A woven collar.
                var neck = context
                neck.clip(to: head)
                neck.fill(Path(CGRect(x: 4, y: 20, width: 16, height: 2.3)), with: .color(woolly ? RGB(0xE0368C).color : pale))
            }

            context.fill(crown, with: .color(alarm ?? RGB(0xFFC12E).color))
            var outline = round
            outline.lineWidth = 0.8
            context.stroke(crown, with: .color(ink), style: outline)
        }
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static let cat: Path = {
        var path = Path()
        path.move(to: p(2.9, 4.6))
        path.addQuadCurve(to: p(8.4, 8.6), control: p(6, 5.6))
        path.addQuadCurve(to: p(15.6, 8.6), control: p(12, 7.9))
        path.addQuadCurve(to: p(21.1, 4.6), control: p(18, 5.6))
        path.addQuadCurve(to: p(21.2, 15), control: p(22.2, 10))
        path.addCurve(to: p(12, 23.4), control1: p(21, 20.6), control2: p(16.6, 23.4))
        path.addCurve(to: p(2.8, 15), control1: p(7.4, 23.4), control2: p(3, 20.6))
        path.addQuadCurve(to: p(2.9, 4.6), control: p(1.8, 10))
        path.closeSubpath()
        return path
    }()

    private static let dog: Path = {
        var path = Path()
        path.move(to: p(7.4, 8.8))
        path.addQuadCurve(to: p(16.6, 8.8), control: p(12, 7.4))
        // The right ear hangs outward and down.
        path.addCurve(to: p(22.6, 16.2), control1: p(20.6, 7.8), control2: p(22.4, 11.6))
        path.addCurve(to: p(18.1, 19), control1: p(22.8, 20), control2: p(19.4, 20.8))
        path.addCurve(to: p(12, 23.6), control1: p(17.2, 22.2), control2: p(15, 23.6))
        path.addCurve(to: p(5.9, 19), control1: p(9, 23.6), control2: p(6.8, 22.2))
        path.addCurve(to: p(1.4, 16.2), control1: p(4.6, 20.8), control2: p(1.2, 20))
        path.addCurve(to: p(7.4, 8.8), control1: p(1.6, 11.6), control2: p(3.4, 7.8))
        path.closeSubpath()
        return path
    }()

    private static let llama: Path = {
        var path = Path()
        // Tall upright ears, a narrow head, and a long neck with a woolly edge.
        path.move(to: p(8.3, 9.4))
        path.addCurve(to: p(5.9, 0.6), control1: p(5.4, 7.6), control2: p(4.8, 3.4))
        path.addCurve(to: p(9.7, 7.9), control1: p(8.2, 2), control2: p(9.5, 5))
        path.addQuadCurve(to: p(14.3, 7.9), control: p(12, 7))
        path.addCurve(to: p(18.1, 0.6), control1: p(14.5, 5), control2: p(15.8, 2))
        path.addCurve(to: p(15.7, 9.4), control1: p(19.2, 3.4), control2: p(18.6, 7.6))
        path.addCurve(to: p(15.4, 17), control1: p(17, 12), control2: p(16.6, 15.4))
        for (y, x) in [(19.2, 16), (21.6, 16.6), (24.4, 17)] as [(CGFloat, CGFloat)] {
            path.addQuadCurve(to: p(x, y), control: p(x + 1.7, y - 1.4))
        }
        path.addLine(to: p(7, 24.4))
        for (y, x) in [(21.6, 7.4), (19.2, 8), (17, 8.6)] as [(CGFloat, CGFloat)] {
            path.addQuadCurve(to: p(x, y), control: p(x - 2, y + 1.2))
        }
        path.addCurve(to: p(8.3, 9.4), control1: p(7.4, 15.4), control2: p(7, 12))
        path.closeSubpath()
        return path
    }()
}
