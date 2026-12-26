import SwiftUI

/// The head of a cat, a dog or a llama, wearing the crown. Drawn on a 24-unit grid.
struct AnimalQueen: View {
    enum Kind { case cat, dog, llama }

    /// The ways the llama has been drawn.
    enum Llama: String, CaseIterable {
        /// Facing out, with tall ears.
        case tall
        /// Facing out, with short ears, a tuft of wool and a long muzzle.
        case tufted
        /// Facing out, a pale face in brown wool.
        case shaggy
        /// Head and neck from the side.
        case profile
        /// All of it, from the side, with a blanket on its back.
        case standing
        // The second set: slim upright ears that curve in at the tips, and the crown set
        // squarely on the head between them.
        /// Facing out, cream wool and a long neck.
        case fluffy
        /// Facing out, a pale face in brown wool.
        case maned
        /// Facing out, a deep fringe and closed eyes.
        case drowsy
        /// Head and neck from the side.
        case gazing
        /// All of it, from the side, with a blanket on its back.
        case strolling

        /// The one on the board. Debug builds take another by name: `-debugLlama maned`.
        static let chosen: Llama = {
            #if DEBUG
            if let name = UserDefaults.standard.string(forKey: "debugLlama"), let look = Llama(rawValue: name) {
                return look
            }
            #endif
            return .strolling
        }()
    }

    let kind: Kind
    let ink: Color
    /// The color of the face and of the edge that lifts the head off the board.
    let pale: Color
    /// One color for head and crown, for a queen that breaks a rule.
    var alarm: Color?
    var llama = Llama.chosen

    /// How much larger the canvas is than the view. A canvas cuts off whatever leaves it, and
    /// outlines, feet and crowns reach a little past the grid.
    private static let room: CGFloat = 1.4

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            drawing
                .frame(width: side * Self.room, height: side * Self.room)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }

    private var drawing: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / Self.room / 26
            context.translateBy(x: size.width / 2 - 12 * unit, y: size.height / 2 - 12 * unit)
            context.scaleBy(x: unit, y: unit)
            let ink = alarm ?? ink
            if kind == .llama {
                switch llama {
                case .tall: break
                case .tufted, .shaggy, .profile, .standing:
                    drawLlama(on: context, ink: ink)
                    return
                case .fluffy, .maned, .drowsy, .gazing, .strolling:
                    drawSecondLlama(on: context, ink: ink)
                    return
                }
            }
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

    /// The later llamas. Each is an outline in wool, some details and a crown.
    private func drawLlama(on context: GraphicsContext, ink: Color) {
        let calm = alarm == nil
        let cream = calm ? RGB(0xFFF3DC).color : ink, brown = calm ? RGB(0xC58A56).color : ink
        let tan = calm ? RGB(0xE9C79C).color : ink, features = calm ? ink : pale
        let pink = calm ? RGB(0xE0368C).color : pale, gold = calm ? RGB(0xFFC12E).color : ink
        func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
        }
        func block(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ corner: CGFloat = 0.8) -> Path {
            Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: corner)
        }
        func puffs(_ list: [(CGFloat, CGFloat, CGFloat)]) -> Path {
            list.reduce(Path()) { $0.union(ellipse($1.0, $1.1, $1.2, $1.2)) }
        }
        func ear(_ x: CGFloat, _ y: CGFloat, height: CGFloat, lean: CGFloat) -> Path {
            var path = Path()
            path.move(to: Self.p(x - 1.5, y))
            path.addQuadCurve(to: Self.p(x + lean, y - height), control: Self.p(x - 2.2 + lean * 0.2, y - height * 0.7))
            path.addQuadCurve(to: Self.p(x + 1.5, y), control: Self.p(x + 1.9 + lean, y - height * 0.45))
            path.closeSubpath()
            return path
        }
        func outline(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
        func pen(_ points: [CGPoint], _ width: CGFloat) {
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: .color(features), style: outline(width))
        }

        let body: Path, crown: CGRect, color: Color
        switch llama {
        case .tufted, .shaggy:
            let neck = puffs([(8.4, 18.4, 2.3), (7.6, 21.6, 2.5), (15.6, 18.4, 2.3), (16.4, 21.6, 2.5)])
                .union(block(7.6, 15, 8.8, 9.2, 0.4))
            let ears = ear(7.3, 10.4, height: 6, lean: -1.9).union(ear(16.7, 10.4, height: 6, lean: 1.9))
            let tuft = puffs([(8.7, 9.2, 2.1), (10.8, 7.9, 2.2), (13.2, 7.9, 2.2), (15.3, 9.2, 2.1)])
            let cheeks = llama == .shaggy ? puffs([(7.3, 12, 2), (16.7, 12, 2), (7.2, 15, 2.1), (16.8, 15, 2.1)]) : Path()
            body = neck.union(ears).union(tuft).union(cheeks).union(ellipse(12, 12.6, 4.6, 5.6)).union(ellipse(12, 17, 3.7, 3.3))
            crown = CGRect(x: 8, y: -1.7, width: 8, height: 8)
            color = llama == .shaggy ? brown : cream
        case .profile:
            var head = Path()
            head.move(to: Self.p(17.4, 9))
            head.addQuadCurve(to: Self.p(9.6, 7.4), control: Self.p(14, 5.4))
            head.addQuadCurve(to: Self.p(3.9, 10.6), control: Self.p(7.4, 9.7))
            head.addCurve(to: Self.p(4.4, 15.2), control1: Self.p(1.4, 11.4), control2: Self.p(1.6, 15))
            head.addQuadCurve(to: Self.p(11.4, 15.6), control: Self.p(8.6, 15.4))
            head.addQuadCurve(to: Self.p(10.6, 24.4), control: Self.p(11.9, 20))
            head.addLine(to: Self.p(20.6, 24.4))
            head.addQuadCurve(to: Self.p(17.4, 9), control: Self.p(20, 16))
            head.closeSubpath()
            body = head.union(puffs([(18, 11.4, 1.7), (18.8, 14.5, 1.8), (19.5, 17.7, 1.9), (20.2, 21, 2)]))
                .union(ear(16.9, 9.6, height: 7.4, lean: 2.6)).union(ear(13.6, 7.8, height: 6.4, lean: 0.2))
            crown = CGRect(x: 5, y: 0.6, width: 7, height: 7)
            color = cream
        case .standing:
            var neck = Path()
            neck.addLines([Self.p(6.4, 6), Self.p(10.6, 6), Self.p(12.4, 15), Self.p(7.6, 17.4)])
            neck.closeSubpath()
            body = neck.union(ellipse(7.6, 7.6, 3, 2.4)).union(block(1.6, 7, 6.4, 3.5, 1.7))
                .union(ear(9.4, 6.6, height: 4.6, lean: 0.9))
                .union(puffs([(9.8, 16.4, 3), (13, 15.2, 3), (16.4, 15.2, 3), (19, 16.6, 2.9), (14.4, 17.6, 3.2), (22, 14.2, 1.6)]))
                .union(block(8.2, 17, 2.4, 7.2)).union(block(11.6, 18, 2.2, 6.2))
                .union(block(16.4, 18, 2.2, 6.2)).union(block(19.4, 17, 2.4, 7.2))
            crown = CGRect(x: 3.8, y: -1.1, width: 6.6, height: 6.6)
            color = cream
        default:
            return
        }

        let crownPath = CrownShape().path(in: crown)
        context.stroke(body, with: .color(pale), style: outline(3.4))
        context.stroke(crownPath, with: .color(pale), style: outline(2.8))
        context.stroke(body, with: .color(ink), style: outline(1.8))
        context.fill(body, with: .color(color))

        switch llama {
        case .tufted, .shaggy:
            if calm {
                if llama == .shaggy {
                    context.fill(ellipse(12, 13.6, 3.9, 5.1), with: .color(cream))
                    context.fill(puffs([(9.6, 9, 1.6), (12, 8.6, 1.8), (14.4, 9, 1.6)]), with: .color(brown))
                }
                context.fill(ellipse(12, 17.1, 3.1, 2.6), with: .color(tan))
            }
            context.fill(ellipse(9.4, 12.6, 0.95, 1.15), with: .color(features))
            context.fill(ellipse(14.6, 12.6, 0.95, 1.15), with: .color(features))
            pen([Self.p(10.6, 15.9), Self.p(12, 17), Self.p(13.4, 15.9)], 0.95)
            pen([Self.p(12, 17), Self.p(12, 18.4)], 0.8)
            var collar = context
            collar.clip(to: body)
            collar.fill(Path(CGRect(x: 3, y: 21.3, width: 18, height: 1.9)), with: .color(pink))
        case .profile:
            context.fill(ellipse(9.6, 10.7, 1, 1.2), with: .color(features))
            context.fill(ellipse(4.3, 12, 0.55, 0.45), with: .color(features))
            pen([Self.p(3.4, 13.7), Self.p(6.8, 13.5)], 0.75)
            var collar = context
            collar.clip(to: body)
            collar.fill(Path(CGRect(x: 8, y: 19.4, width: 16, height: 2)), with: .color(pink))
        case .standing:
            context.fill(ellipse(6.6, 7.9, 0.8, 0.9), with: .color(features))
            pen([Self.p(2.4, 9), Self.p(4.4, 9)], 0.6)
            context.fill(block(12.4, 11.9, 5.8, 6.2, 0.6), with: .color(pink))
            if calm {
                context.fill(Path(CGRect(x: 12.4, y: 14.2, width: 5.8, height: 1.5)), with: .color(gold))
            }
        default:
            break
        }
        context.fill(crownPath, with: .color(gold))
        context.stroke(crownPath, with: .color(ink), style: outline(0.8))
    }

    /// The second set of llamas.
    private func drawSecondLlama(on context: GraphicsContext, ink: Color) {
        let calm = alarm == nil
        var context = context
        if llama == .strolling, !calm {
            // It is the tallest and widest, so it is drawn smaller to stay inside the red ring.
            context.translateBy(x: 12, y: 12)
            context.scaleBy(x: 0.86, y: 0.86)
            context.translateBy(x: -12.3, y: -11.6)
        }
        let cream = calm ? RGB(0xFFF3DC).color : ink, brown = calm ? RGB(0xC58A56).color : ink
        let blush = calm ? RGB(0xF2B8A0).color : pale, features = calm ? ink : pale
        let pink = calm ? RGB(0xE0368C).color : pale, gold = calm ? RGB(0xFFC12E).color : ink
        func outline(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
        func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
        }
        func block(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ corner: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: corner)
        }
        func puffs(_ list: [(CGFloat, CGFloat, CGFloat)]) -> Path {
            list.reduce(Path()) { $0.union(ellipse($1.0, $1.1, $1.2, $1.2)) }
        }
        /// Shaped like a banana: it bows outward and its tip comes back in. `side` is -1 for left.
        func ear(_ x: CGFloat, _ y: CGFloat, _ height: CGFloat, side: CGFloat, width: CGFloat = 1) -> Path {
            var path = Path()
            path.move(to: Self.p(x - side * 1.2 * width, y))
            path.addCurve(
                to: Self.p(x + side * 0.7 * width, y - height),
                control1: Self.p(x - side * 0.5 * width, y - height * 0.35), control2: Self.p(x + side * 0.7 * width, y - height * 0.6))
            path.addCurve(
                to: Self.p(x + side * 1.3 * width, y + 0.6),
                control1: Self.p(x + side * 2.9 * width, y - height * 0.8), control2: Self.p(x + side * 2.8 * width, y - height * 0.25))
            path.closeSubpath()
            return path
        }
        func draw(_ points: [CGPoint], _ width: CGFloat) {
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: .color(features), style: outline(width))
        }
        func bend(_ from: CGPoint, _ to: CGPoint, _ control: CGPoint, _ width: CGFloat) {
            var path = Path()
            path.move(to: from)
            path.addQuadCurve(to: to, control: control)
            context.stroke(path, with: .color(features), style: outline(width))
        }

        let body: Path
        /// The middle of the crown's foot, and its width.
        let seat: (x: CGFloat, y: CGFloat, width: CGFloat)
        switch llama {
        case .fluffy, .maned, .drowsy:
            let neck = block(8, 15, 8, 10, 0.5)
                .union(puffs([(8.6, 18.6, 1.7), (15.4, 18.6, 1.7), (8, 21.2, 1.9), (16, 21.2, 1.9), (7.6, 23.4, 1.6), (16.4, 23.4, 1.6)]))
            let ears = ear(7.7, 9.8, 6.2, side: -1).union(ear(16.3, 9.8, 6.2, side: 1))
            var wool = puffs([(9, 9.2, 1.9), (10.9, 8.2, 1.9), (13.1, 8.2, 1.9), (15, 9.2, 1.9)])
            if llama == .maned {
                wool = wool.union(puffs([(8, 11.6, 1.7), (16, 11.6, 1.7), (7.8, 14, 1.7), (16.2, 14, 1.7), (8.2, 16.4, 1.7), (15.8, 16.4, 1.7)]))
            }
            body = neck.union(ears).union(wool).union(ellipse(12, 12.4, 4.2, 5)).union(ellipse(12, 16, 3, 3.2))
            seat = (12, 6.2, 6.6)
        case .gazing:
            var neck = Path()
            neck.move(to: Self.p(9.6, 12))
            neck.addQuadCurve(to: Self.p(9.4, 25), control: Self.p(11.2, 19))
            neck.addLine(to: Self.p(19.4, 25))
            neck.addQuadCurve(to: Self.p(16.6, 9), control: Self.p(19, 16))
            neck.closeSubpath()
            body = neck.union(ellipse(12.8, 10.4, 4.3, 3.9)).union(block(3.6, 10, 9, 5, 2.4))
                .union(puffs([(16.8, 11.4, 1.7), (17.6, 14.2, 1.8), (18.3, 17.2, 1.9), (18.9, 20.3, 1.9), (19.2, 23, 1.8)]))
                .union(ear(9.5, 8.4, 5.4, side: -1, width: 0.85)).union(ear(16.3, 8.6, 5.6, side: 1, width: 0.95))
            seat = (12.9, 6.3, 6.2)
        default:
            var neck = Path()
            neck.addLines([Self.p(5.8, 5), Self.p(10.1, 5), Self.p(11.8, 17), Self.p(7, 18)])
            neck.closeSubpath()
            body = neck.union(ellipse(7.9, 5.4, 2.9, 2.5)).union(block(1.6, 5.2, 6.5, 3.4, 1.7))
                .union(ear(5.6, 4.2, 4.2, side: -1, width: 0.65)).union(ear(10.3, 4.2, 4.2, side: 1, width: 0.65))
                .union(puffs([(9.8, 17.2, 2.8), (12.8, 16, 2.7), (16, 15.8, 2.7), (18.8, 16.8, 2.8), (14.2, 18, 2.9), (21.6, 14.8, 1.5)]))
                .union(block(7.9, 18, 2.2, 7, 0.7)).union(block(11.2, 19, 2, 6, 0.7))
                .union(block(16.2, 19, 2, 6, 0.7)).union(block(19.3, 18, 2.2, 7, 0.7))
            seat = (7.95, 2.8, 5.2)
        }

        // One solid piece, simpler than the app's crown, so it stays clear when it is this small.
        let half = seat.width / 2, tall = seat.width * 0.94
        var crown = Path()
        crown.addLines([
            Self.p(seat.x - half * 0.8, seat.y), Self.p(seat.x - half, seat.y - tall * 0.76),
            Self.p(seat.x - half * 0.42, seat.y - tall * 0.42), Self.p(seat.x, seat.y - tall),
            Self.p(seat.x + half * 0.42, seat.y - tall * 0.42), Self.p(seat.x + half, seat.y - tall * 0.76),
            Self.p(seat.x + half * 0.8, seat.y),
        ])
        crown.closeSubpath()

        context.stroke(body, with: .color(pale), style: outline(3.4))
        context.stroke(crown, with: .color(pale), style: outline(2.8))
        context.stroke(body, with: .color(ink), style: outline(1.7))
        context.fill(body, with: .color(llama == .maned ? brown : cream))

        switch llama {
        case .fluffy, .maned, .drowsy:
            if calm {
                for side in [-1, 1] as [CGFloat] {
                    context.fill(ear(12 + side * 4.5, 8.4, 3.7, side: side, width: 0.42), with: .color(blush))
                }
                if llama == .maned {
                    context.fill(ellipse(12, 13, 3.5, 4.4).union(ellipse(12, 16, 2.6, 2.8)), with: .color(cream))
                    context.fill(puffs([(9.8, 9.2, 1.5), (12, 8.9, 1.7), (14.2, 9.2, 1.5)]), with: .color(brown))
                }
            }
            if llama == .drowsy {
                // The fringe hangs in three locks over the brow.
                bend(Self.p(8.6, 10.6), Self.p(10.9, 10.7), Self.p(9.8, 12), 0.7)
                bend(Self.p(10.9, 10.7), Self.p(13.1, 10.7), Self.p(12, 12.4), 0.7)
                bend(Self.p(13.1, 10.7), Self.p(15.4, 10.6), Self.p(14.2, 12), 0.7)
                for side in [-1, 1] as [CGFloat] {
                    bend(Self.p(12 + side * 1.5, 13.4), Self.p(12 + side * 3.5, 13.3), Self.p(12 + side * 2.6, 14.7), 0.8)
                    draw([Self.p(12 + side * 3.4, 13.6), Self.p(12 + side * 4.1, 14.2)], 0.6)
                    if calm { context.fill(ellipse(12 + side * 3, 15.6, 0.9, 0.6), with: .color(blush)) }
                }
            } else {
                context.fill(ellipse(9.7, 12.7, 0.85, 1.05), with: .color(features))
                context.fill(ellipse(14.3, 12.7, 0.85, 1.05), with: .color(features))
            }
            if llama == .drowsy {
                // A small nose and a smile.
                var nose = Path()
                nose.addLines([Self.p(11.1, 15.3), Self.p(12.9, 15.3), Self.p(12, 16.3)])
                nose.closeSubpath()
                context.fill(nose, with: .color(features))
                context.stroke(nose, with: .color(features), style: outline(0.4))
                bend(Self.p(10.6, 17), Self.p(12, 16.6), Self.p(11.5, 17.9), 0.6)
                bend(Self.p(12, 16.6), Self.p(13.4, 17), Self.p(12.5, 17.9), 0.6)
            } else {
                // Slanted nostrils over a split lip.
                draw([Self.p(10.7, 14.9), Self.p(11.3, 15.6)], 0.8)
                draw([Self.p(13.3, 14.9), Self.p(12.7, 15.6)], 0.8)
                draw([Self.p(12, 16.1), Self.p(12, 17)], 0.6)
                bend(Self.p(10.5, 17.3), Self.p(12, 17), Self.p(11.3, 17.9), 0.6)
                bend(Self.p(12, 17), Self.p(13.5, 17.3), Self.p(12.7, 17.9), 0.6)
            }
            var collar = context
            collar.clip(to: body)
            collar.fill(Path(CGRect(x: 3, y: 21.2, width: 18, height: 1.8)), with: .color(pink))
        case .gazing:
            context.fill(ellipse(10.8, 10.6, 0.95, 1.15), with: .color(features))
            context.fill(ellipse(5.3, 11.7, 0.5, 0.4), with: .color(features))
            bend(Self.p(4.6, 13.2), Self.p(8.2, 13), Self.p(6.6, 13.9), 0.7)
            var collar = context
            collar.clip(to: body)
            collar.fill(Path(CGRect(x: 7, y: 20, width: 16, height: 1.9)), with: .color(pink))
        default:
            context.fill(ellipse(6.8, 5.6, 0.7, 0.85), with: .color(features))
            draw([Self.p(2.5, 7.1), Self.p(4.6, 7.1)], 0.55)
            context.fill(block(12, 12.9, 5.6, 5.8, 0.6), with: .color(pink))
            if calm {
                context.fill(Path(CGRect(x: 12, y: 15.1, width: 5.6, height: 1.4)), with: .color(gold))
            }
        }
        context.fill(crown, with: .color(gold))
        // In red, a pale edge keeps the crown apart from the ears.
        context.stroke(crown, with: .color(calm ? ink : pale), style: outline(0.9))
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
