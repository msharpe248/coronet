import SwiftUI
import PuzzleCore

/// The playable board: the coloured regions, the marks on top, and the touch handling.
struct BoardView: View {
    @Environment(\.theme) private var theme
    let session: GameSession

    @State private var touch: Touch?
    @State private var look: Look?

    /// One finger-down to finger-up.
    private struct Touch {
        let id = UUID()
        let cell: Int
        var painting = false
        var heldLongEnough = false
    }

    /// One finger-down to finger-up while the Lines tool is on.
    private struct Look {
        /// What was lit before the touch, and what the touch landed on.
        let before: Highlight?
        let first: Highlight?
        var strayed = false
    }

    /// Room around the board. The Lines tool needs more, for the tabs at the line ends.
    private var padding: CGFloat { session.linesOn ? 26 : 6 }

    var body: some View {
        let geometry = session.geometry
        GeometryReader { proxy in
            // Where the board will be once any change of padding has settled.
            let fit = geometry.fit(in: proxy.size, padding: padding)
            BoardLayers(session: session, theme: theme, size: proxy.size, padding: padding)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let point = fit.unit(value.location)
                            if session.linesOn {
                                looked(at: point)
                            } else {
                                // A small wobble during a tap must not start painting, so require real travel.
                                let travelled = hypot(value.translation.width, value.translation.height) > fit.scale * 0.35
                                moved(to: geometry.cell(at: point), travelled: travelled)
                            }
                        }
                        .onEnded { _ in
                            lookEnded()
                            lifted()
                        })
        }
        .aspectRatio(geometry.bounds.width / geometry.bounds.height, contentMode: .fit)
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: session.linesOn)
        .sensoryFeedback(.impact(weight: .light), trigger: session.queenCount)
        .sensoryFeedback(.success, trigger: session.solved) { _, solved in solved }
        .sensoryFeedback(.selection, trigger: session.highlight)
        #if DEBUG
        .task {
            // `-debugLook "2.5,3.5|-0.3,1.5"`: one touch per point, given in board units.
            guard session.linesOn, let text = UserDefaults.standard.string(forKey: "debugLook") else { return }
            for touch in text.split(separator: "|") {
                let numbers = touch.split(separator: ",").compactMap { Double($0) }
                guard numbers.count == 2 else { continue }
                looked(at: CGPoint(x: numbers[0], y: numbers[1]))
                lookEnded()
            }
        }
        #endif
        .accessibilityElement()
        .accessibilityLabel("Board, \(session.queenCount) of \(session.queensNeeded) queens placed")
    }

    // MARK: The Lines tool

    /// A touch on a cell lights up everything that cell shares; a touch off the board lights
    /// up the line that ends nearest to it. The highlight follows the finger.
    private func looked(at point: CGPoint) {
        let geometry = session.geometry
        let found = geometry.cell(containing: point).map(Highlight.cell)
            ?? geometry.lineEnd(near: point).map { Highlight.line($0.unit) }
        if look == nil {
            look = Look(before: session.highlight, first: found)
        }
        if found != look?.first {
            look?.strayed = true
        }
        if let found, found != session.highlight {
            session.highlight = found
        }
    }

    /// Touching what is already lit, and nothing else, turns it off.
    private func lookEnded() {
        guard let ended = look else { return }
        look = nil
        if ended.before != nil, ended.before == ended.first, !ended.strayed {
            session.highlight = nil
        }
    }

    // MARK: Marking

    private func moved(to cell: Int?, travelled: Bool) {
        guard !session.solved, !session.linesOn else { return }
        guard var current = touch else {
            guard let cell else { return }
            let started = Touch(cell: cell)
            touch = started
            // Press and hold places a queen directly.
            Task {
                try? await Task.sleep(for: .milliseconds(380))
                guard touch?.id == started.id, touch?.painting == false else { return }
                touch?.heldLongEnough = true
                session.toggleQueen(cell)
            }
            return
        }
        guard let cell, !current.heldLongEnough, current.painting || (cell != current.cell && travelled) else { return }
        if !current.painting {
            current.painting = true
            touch = current
            session.beginStroke(at: current.cell)
        }
        session.continueStroke(at: cell)
    }

    private func lifted() {
        guard let current = touch else { return }
        touch = nil
        if current.painting {
            session.endStroke()
        } else if !current.heldLongEnough {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) {
                session.tap(current.cell)
            }
        }
    }
}

/// Everything drawn for the board. The padding is animated, so the board glides to its new
/// size when the Lines tool opens room for its tabs.
private struct BoardLayers: View, @preconcurrency Animatable {
    let session: GameSession
    let theme: Theme
    let size: CGSize
    var padding: CGFloat

    var animatableData: CGFloat {
        get { padding }
        set { padding = newValue }
    }

    var body: some View {
        let geometry = session.geometry
        let fit = geometry.fit(in: size, padding: padding)
        let highlight = session.hint == nil ? session.highlight : nil
        ZStack {
            BoardCanvas(puzzle: session.puzzle, geometry: geometry, fit: fit, theme: theme)
            if highlight != nil {
                FocusCanvas(
                    geometry: geometry, fit: fit, theme: theme, lit: session.highlightCells, bands: session.highlightBands,
                    rings: chosenCell(highlight), dashed: false, dimming: 0.56)
            }
            // A hint about no cell in particular, like Check's verdict, leaves the board as it is.
            if let hint = session.hint, !hint.focus.isEmpty {
                FocusCanvas(
                    geometry: geometry, fit: fit, theme: theme, lit: hint.focus, bands: hint.bands,
                    rings: hint.targets, dashed: true, dimming: 0.62)
            }
            ForEach(0..<geometry.centers.count, id: \.self) { cell in
                MarkView(
                    shown: session.shown(cell),
                    size: fit.scale * 0.62,
                    delay: session.distanceFromLastQueen(cell) * 0.028,
                    celebrate: session.solved,
                    celebrateDelay: Double(geometry.centers[cell].x - geometry.bounds.minX) * 0.05,
                    backdrop: highlight == nil ? clearing(cell) : nil)
                    .position(fit.point(geometry.centers[cell]))
            }
            if session.linesOn {
                LineTabs(geometry: geometry, fit: fit, theme: theme, chosen: chosenLines(highlight))
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
    }

    private func chosenCell(_ highlight: Highlight?) -> Set<Int> {
        if case .cell(let cell) = highlight { [cell] } else { [] }
    }

    private func chosenLines(_ highlight: Highlight?) -> Set<UnitRef> {
        switch highlight {
        case nil: []
        case .cell(let cell): Set(session.lines(through: cell))
        case .line(let unit): [unit]
        }
    }

    /// The color a mark clears around itself, in the themes with a texture under the marks.
    /// None while a hint is showing: the patches would shine through its dimming and bands.
    private func clearing(_ cell: Int) -> Color? {
        guard theme.clearsUnderMarks, session.hint?.focus.isEmpty ?? true else { return nil }
        return theme.cellFill(session.puzzle.regions[cell]).color
    }
}

/// One cell's mark: a cross the player drew, a dot for an automatic cross, or a queen.
struct MarkView: View {
    @Environment(\.theme) private var theme
    let shown: Shown
    let size: CGFloat
    var delay: Double = 0
    var celebrate = false
    var celebrateDelay: Double = 0
    /// The cell's own color, in themes that draw a texture under the marks. The mark clears
    /// a soft patch of it around itself, so a cross is never lost in crosshatching.
    var backdrop: Color?

    var body: some View {
        ZStack {
            switch shown {
            case .none:
                EmptyView()
            case .cross:
                CrossShape()
                    .stroke(markColor.opacity(0.75), style: StrokeStyle(lineWidth: max(1.4, size * 0.07), lineCap: .round))
                    .frame(width: size * 0.5, height: size * 0.5)
                    .background(clearing(size * 0.46))
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
            case .dot:
                (theme.style == .pixel ? AnyShape(Rectangle()) : AnyShape(Circle()))
                    .fill(markColor.opacity(0.55))
                    .frame(width: size * 0.2, height: size * 0.2)
                    .background(clearing(size * 0.3))
                    .transition(.scale(scale: 0.1).combined(with: .opacity))
            case .queen, .clash, .wrong:
                crown
                    .background(clearing(size * 0.66))
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
            }
        }
        .frame(width: size, height: size)
        .animation(.spring(response: 0.3, dampingFraction: 0.6).delay(shown == .dot ? delay : 0), value: shown)
    }

    private var markColor: Color {
        theme.mark
    }

    @ViewBuilder private func clearing(_ radius: CGFloat) -> some View {
        if let backdrop {
            Circle()
                .fill(RadialGradient(
                    stops: [.init(color: backdrop, location: 0), .init(color: backdrop, location: 0.6), .init(color: backdrop.opacity(0), location: 1)],
                    center: .center, startRadius: 0, endRadius: radius))
                .frame(width: radius * 2, height: radius * 2)
        }
    }

    private var animal: AnimalQueen.Kind? {
        switch theme.style {
        case .cats: .cat
        case .dogs: .dog
        case .llamas: .llama
        default: nil
        }
    }

    @ViewBuilder private var crown: some View {
        // A wrong queen is drawn like a clashing one, but its ring is broken: nothing on the
        // board contradicts it yet.
        let clash = shown == .clash || shown == .wrong
        ZStack {
            if clash {
                Circle()
                    .strokeBorder(theme.clash.color, style: StrokeStyle(
                        lineWidth: max(1.5, size * 0.06), dash: shown == .wrong ? [size * 0.13, size * 0.1] : []))
                    .frame(width: size * 1.05, height: size * 1.05)
            }
            Group {
                if let animal {
                    // The heads carry more detail than a plain crown, so they are drawn larger.
                    AnimalQueen(kind: animal, ink: theme.ink.color, pale: RGB(0xFFFDF8).color, alarm: clash ? theme.clash.color : nil)
                        .scaleEffect(clash ? 1.1 : 1.36)
                } else if clash {
                    CrownShape().fill(theme.clash.color)
                } else {
                    switch theme.style {
                    case .paper:
                        CrownShape().fill(theme.ink.color)
                    case .glass:
                        // A dark edge keeps the gold readable on the yellow and orange panes.
                        CrownShape()
                            .fill(LinearGradient(
                                colors: [RGB(0xFFF6D2).color, RGB(0xF0CC72).color, RGB(0xC2922F).color],
                                startPoint: .top, endPoint: .bottom))
                            .overlay(CrownShape().stroke(RGB(0x2A1C05).color.opacity(0.85), style: StrokeStyle(lineWidth: max(0.8, size * 0.035), lineJoin: .round)))
                            .shadow(color: RGB(0x1A1030).color.opacity(0.7), radius: size * 0.05, y: size * 0.02)
                    case .tiles:
                        CrownShape().fill(.white)
                            .shadow(color: .black.opacity(0.5), radius: 1, y: size * 0.045)
                    case .chalk:
                        // The board colour around the crown keeps it clear of the chalk shading.
                        CrownShape().fill(.white)
                            .background(CrownShape().stroke(theme.backgroundBottom.color.opacity(0.85), style: StrokeStyle(lineWidth: max(2, size * 0.1), lineJoin: .round)))
                    case .watercolor:
                        CrownShape().fill(theme.ink.color.opacity(0.92))
                    case .patterns, .night, .atlas:
                        CrownShape().fill(theme.ink.color)
                    case .quilt:
                        // Cut from dark felt and sewn on with a pale edge.
                        CrownShape().fill(theme.ink.color)
                            .background(CrownShape().stroke(RGB(0xFFFBF0).color.opacity(0.9), style: StrokeStyle(lineWidth: max(2, size * 0.09), lineJoin: .round)))
                    case .neon:
                        CrownShape().fill(.white)
                            .shadow(color: theme.accent.color, radius: size * 0.1)
                            .shadow(color: theme.accent.color.opacity(0.7), radius: size * 0.22)
                    case .riso:
                        // A second ink, printed a little out of place.
                        CrownShape().fill(theme.ink.color)
                            .background(CrownShape().fill(theme.region(0).color.opacity(0.85)).offset(x: size * 0.06, y: size * 0.045))
                    case .blueprint:
                        CrownShape().fill(Color.white.opacity(0.18))
                            .overlay(CrownShape().stroke(.white, style: StrokeStyle(lineWidth: max(1.2, size * 0.06), lineJoin: .miter)))
                    case .blossom:
                        CrownShape().fill(theme.ink.color)
                            .background(CrownShape().stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: max(2, size * 0.09), lineJoin: .round)))
                    case .starlight:
                        CrownShape().fill(RGB(0xFFE9B0).color)
                            .shadow(color: theme.accent.color.opacity(0.9), radius: size * 0.1)
                    case .pixel:
                        PixelCrownShape().fill(.white)
                            .background(PixelCrownShape().fill(Color.black.opacity(0.6)).offset(x: size * 0.07, y: size * 0.07))
                    case .cats, .dogs, .llamas:
                        EmptyView()  // Drawn above.
                    }
                }
            }
            .frame(width: size * 0.78, height: size * 0.78)
        }
        .scaleEffect(celebrate ? 1.16 : 1)
        .animation(.spring(response: 0.35, dampingFraction: 0.45).delay(celebrate ? celebrateDelay : 0), value: celebrate)
    }
}

private struct CrossShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}

/// Draws the regions in the current theme. Redrawn only when the puzzle, size or theme changes.
struct BoardCanvas: View {
    let puzzle: Puzzle
    let geometry: BoardGeometry
    let fit: BoardGeometry.Fit
    let theme: Theme

    var body: some View {
        let grain = Image(decorative: Grain.tile, scale: 1)
        Canvas { context, size in
            let painter = BoardPainter(puzzle: puzzle, geometry: geometry, fit: fit, theme: theme, size: size, grain: grain)
            let unit = fit.scale
            let polygons = painter.polygons
            let round = StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
            func regionPaths() -> [(path: Path, box: CGRect)] { painter.regionPaths() }
            func rubGrain(_ context: inout GraphicsContext, strength: Double) { painter.rubGrain(&context, strength: strength) }
            func edges(_ list: [BoardGeometry.Edge]) -> Path { painter.edges(list) }
            func stroke(_ path: Path, _ color: Color, _ width: CGFloat) {
                var style = round
                style.lineWidth = width
                context.stroke(path, with: .color(color), style: style)
            }

            switch theme.style {
            case .paper:
                for (cell, path) in polygons.enumerated() {
                    let color = theme.region(puzzle.regions[cell]).color
                    context.fill(path, with: .color(color))
                    stroke(path, color, 0.8)
                }
                stroke(edges(geometry.inner), theme.ink.color.opacity(0.26), max(0.6, unit * 0.018))
                stroke(edges(geometry.borders), theme.ink.color, max(2, unit * 0.07))

            case .glass:
                for (cell, path) in polygons.enumerated() {
                    let base = theme.region(puzzle.regions[cell])
                    let box = path.boundingRect
                    context.fill(path, with: .linearGradient(
                        Gradient(stops: [
                            .init(color: base.lighter(0.32).color, location: 0),
                            .init(color: base.color, location: 0.55),
                            .init(color: base.darker(0.3).color, location: 1),
                        ]),
                        startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.maxX, y: box.maxY)))
                }
                stroke(edges(geometry.inner), RGB(0x0A0A16).color.opacity(0.75), max(0.8, unit * 0.03))
                stroke(edges(geometry.borders), RGB(0x07070F).color, max(2.5, unit * 0.1))
                stroke(edges(geometry.borders), theme.accent.color.opacity(0.7), max(0.5, unit * 0.02))

            case .tiles:
                let tray = RGB(0x0D1219).color
                for path in polygons {
                    context.fill(path, with: .color(tray))
                    stroke(path, tray, unit * 0.2)
                }
                for (cell, path) in polygons.enumerated() {
                    context.fill(path, with: .color(theme.region(puzzle.regions[cell]).darker(0.42).color))
                }
                stroke(edges(geometry.borders), tray, max(3, unit * 0.14))
                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: .black.opacity(0.5), radius: unit * 0.02, x: 0, y: unit * 0.04))
                    for (cell, corners) in geometry.corners.enumerated() {
                        let centre = geometry.centers[cell]
                        let inset = corners.map {
                            CGPoint(x: centre.x + ($0.x - centre.x) * 0.84, y: centre.y + ($0.y - centre.y) * 0.84)
                        }
                        let path = polygon(for: inset)
                        let base = theme.region(puzzle.regions[cell])
                        let box = path.boundingRect
                        let shading = GraphicsContext.Shading.linearGradient(
                            Gradient(stops: [
                                .init(color: base.lighter(0.3).color, location: 0),
                                .init(color: base.color, location: 0.5),
                                .init(color: base.darker(0.14).color, location: 1),
                            ]),
                            startPoint: CGPoint(x: box.midX, y: box.minY), endPoint: CGPoint(x: box.midX, y: box.maxY))
                        layer.fill(path, with: shading)
                        var style = round
                        style.lineWidth = unit * 0.07
                        layer.stroke(path, with: shading, style: style)
                    }
                }

            case .chalk:
                let board = theme.backgroundTop
                context.drawLayer { layer in
                    // Each region is rubbed in lightly, then shaded with strokes of its chalk.
                    for (cell, path) in polygons.enumerated() {
                        let fill = theme.region(puzzle.regions[cell]).mixed(with: board, 0.66).color
                        layer.fill(path, with: .color(fill))
                        layer.stroke(path, with: .color(fill), lineWidth: 0.8)
                    }
                    let spacing = unit * 0.15
                    for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
                        var shading = layer
                        shading.clip(to: shape.path)
                        let color = theme.region(region)
                        let slope: CGFloat = region.isMultiple(of: 2) ? -0.72 : 0.72
                        let reach = shape.box.height * abs(slope)
                        var x = shape.box.minX - reach, line = 0
                        while x < shape.box.maxX + reach {
                            let wobble = unit * 0.05 * (Grain.noise(region, line) - 0.5)
                            var path = Path()
                            path.move(to: CGPoint(x: x + wobble, y: shape.box.maxY))
                            path.addLine(to: CGPoint(x: x + shape.box.height * slope - wobble, y: shape.box.minY))
                            shading.stroke(
                                path, with: .color(color.color.opacity(0.42 + 0.3 * Grain.noise(line, region))),
                                style: StrokeStyle(lineWidth: unit * (0.07 + 0.04 * Grain.noise(region + 7, line)), lineCap: .round))
                            x += spacing
                            line += 1
                        }
                    }
                    var lines = layer
                    lines.stroke(edges(geometry.inner), with: .color(theme.ink.color.opacity(0.22)),
                                 style: StrokeStyle(lineWidth: max(0.6, unit * 0.02), lineCap: .round))
                    // Two passes a hair apart give the heavy lines a chalk edge.
                    let heavy = StrokeStyle(lineWidth: max(2, unit * 0.07), lineCap: .round, lineJoin: .round)
                    lines.stroke(edges(geometry.borders), with: .color(theme.ink.color.opacity(0.9)), style: heavy)
                    lines.translateBy(x: unit * 0.012, y: -unit * 0.012)
                    lines.stroke(edges(geometry.borders), with: .color(theme.ink.color.opacity(0.45)), style: heavy)
                    rubGrain(&layer, strength: 0.6)
                }

            case .watercolor:
                context.drawLayer { layer in
                    for (region, shape) in regionPaths().enumerated() where !shape.path.isEmpty {
                        let base = theme.region(region)
                        var wash = layer
                        wash.clip(to: shape.path)
                        wash.fill(Path(shape.box), with: .color(base.color.opacity(0.6)))
                        // Uneven pigment: a few darker pools and a few lighter blooms.
                        for blot in 0..<6 {
                            let centre = CGPoint(
                                x: shape.box.minX + shape.box.width * Grain.noise(region * 13 + blot, 1),
                                y: shape.box.minY + shape.box.height * Grain.noise(region * 13 + blot, 2))
                            let radius = unit * (0.7 + 1.1 * Grain.noise(region * 13 + blot, 3))
                            let tint = blot.isMultiple(of: 2) ? base.darker(0.12).color.opacity(0.42) : Color.white.opacity(0.34)
                            wash.fill(
                                Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
                                with: .radialGradient(
                                    Gradient(colors: [tint, tint.opacity(0)]), center: centre, startRadius: 0, endRadius: radius))
                        }
                        // Pigment gathers where the wash dries last: along its edges.
                        wash.addFilter(.blur(radius: unit * 0.035))
                        wash.stroke(edges(geometry.borders), with: .color(base.darker(0.3).color.opacity(0.7)),
                                    style: StrokeStyle(lineWidth: unit * 0.15, lineCap: .round, lineJoin: .round))
                    }
                    // A sliver of bare paper is left between neighbouring washes.
                    var gaps = layer
                    gaps.blendMode = .destinationOut
                    gaps.stroke(edges(geometry.borders), with: .color(.black),
                                style: StrokeStyle(lineWidth: max(1.5, unit * 0.05), lineCap: .round, lineJoin: .round))
                    rubGrain(&layer, strength: 0.22)
                }
                // Pencil lines for the cells.
                stroke(edges(geometry.inner), theme.ink.color.opacity(0.3), max(0.5, unit * 0.014))

            case .patterns: painter.patterns(&context)
            case .night: painter.night(&context)
            case .atlas: painter.atlas(&context)
            case .quilt: painter.quilt(&context)
            case .neon: painter.neon(&context)
            case .riso: painter.riso(&context)
            case .blueprint: painter.blueprint(&context)
            case .pixel: painter.pixel(&context)
            case .blossom: painter.blossom(&context)
            case .starlight: painter.starlight(&context)
            case .cats: painter.cats(&context)
            case .dogs: painter.dogs(&context)
            case .llamas: painter.llamas(&context)
            }
        }
    }

    private func polygon(for corners: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(corners.map(fit.point))
        path.closeSubpath()
        return path
    }
}

/// Dims the cells that are not lit, lays a highlighter band along each line and rings the
/// cells that matter most. Used by hints and by the Lines tool.
private struct FocusCanvas: View {
    let geometry: BoardGeometry
    let fit: BoardGeometry.Fit
    let theme: Theme
    let lit: Set<Int>
    /// Each line as its two end cells.
    let bands: [[Int]]
    let rings: Set<Int>
    /// Dashed rings mark cells a hint will change; solid ones the cell the player chose.
    let dashed: Bool
    let dimming: Double

    var body: some View {
        Canvas { context, _ in
            for (cell, corners) in geometry.corners.enumerated() where !lit.contains(cell) {
                var path = Path()
                path.addLines(corners.map(fit.point))
                path.closeSubpath()
                context.fill(path, with: .color(theme.backgroundTop.color.opacity(dimming)))
            }
            let highlighter = theme.isLight ? theme.ink.color.opacity(0.22) : Color.white.opacity(0.3)
            for band in bands where band.count == 2 {
                var path = Path()
                path.move(to: fit.point(geometry.centers[band[0]]))
                path.addLine(to: fit.point(geometry.centers[band[1]]))
                context.stroke(path, with: .color(highlighter), style: StrokeStyle(lineWidth: fit.scale * 0.5, lineCap: .round))
            }
            let ring = theme.isLight ? theme.clash.color : theme.accent.color
            for cell in rings {
                let centre = fit.point(geometry.centers[cell])
                let radius = fit.scale * 0.36
                let circle = Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
                context.stroke(circle, with: .color(ring), style: StrokeStyle(
                    lineWidth: max(2, fit.scale * 0.06), dash: dashed ? [fit.scale * 0.12, fit.scale * 0.09] : []))
            }
        }
    }
}

/// A small tab just off the rim at each end of every line. Touching near one lights up its line.
private struct LineTabs: View {
    let geometry: BoardGeometry
    let fit: BoardGeometry.Fit
    let theme: Theme
    let chosen: Set<UnitRef>

    var body: some View {
        Canvas { context, _ in
            // A tab lies along the outer side of its cell, so it is never longer than half of one.
            let length = min(16, fit.scale * geometry.cornerRadius * 0.6)
            for end in geometry.lineEnds {
                let on = chosen.contains(end.unit)
                let rim = fit.point(end.anchor)
                let gap: CGFloat = on ? 10 : 9
                let centre = CGPoint(x: rim.x + end.outward.x * gap, y: rim.y + end.outward.y * gap)
                let half = (on ? length * 1.15 : length) / 2
                var path = Path()
                path.move(to: CGPoint(x: centre.x - end.outward.y * half, y: centre.y + end.outward.x * half))
                path.addLine(to: CGPoint(x: centre.x + end.outward.y * half, y: centre.y - end.outward.x * half))
                let color = on ? (theme.isLight ? theme.clash.color : theme.accent.color) : theme.ink.color.opacity(0.42)
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: on ? 5 : 3.5, lineCap: .round))
            }
        }
    }
}

/// The speckle that gives chalk and watercolor their texture, and the repeatable randomness
/// behind their uneven strokes. Nothing here changes between launches, so a board always
/// looks the same.
enum Grain {
    /// A square of specks of varying strength, repeated across the board.
    static let tile: CGImage = {
        let side = 128
        var random = SeededRNG(seed: 0xC0FFEE)
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for index in 0..<(side * side) {
            // Most specks are faint; a few are rubbed right through.
            let value = Double(random.next() % 1000) / 1000
            pixels[index * 4 + 3] = UInt8(255 * max(0, value - 0.35) / 0.65)
        }
        let context = CGContext(
            data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return context.makeImage()!
    }()

    /// A repeatable value from 0 to 1 for a pair of numbers.
    static func noise(_ a: Int, _ b: Int) -> CGFloat {
        var hash = UInt64(truncatingIfNeeded: a) &* 0x9E3779B97F4A7C15 ^ UInt64(truncatingIfNeeded: b) &* 0xC2B2AE3D27D4EB4F
        hash ^= hash >> 29
        hash &*= 0xBF58476D1CE4E5B9
        hash ^= hash >> 32
        return CGFloat(hash % 10_000) / 10_000
    }
}
