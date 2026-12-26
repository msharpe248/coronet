import SwiftUI

/// A plain colour that can be lightened or darkened, which SwiftUI's Color cannot do directly.
struct RGB: Equatable, Sendable {
    var r: Double, g: Double, b: Double

    init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255
        g = Double((hex >> 8) & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
    }

    init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    static let white = RGB(0xFFFFFF)
    static let black = RGB(0x000000)

    func mixed(with other: RGB, _ amount: Double) -> RGB {
        RGB(r: r + (other.r - r) * amount, g: g + (other.g - g) * amount, b: b + (other.b - b) * amount)
    }

    func lighter(_ amount: Double) -> RGB { mixed(with: .white, amount) }
    func darker(_ amount: Double) -> RGB { mixed(with: .black, amount) }

    var color: Color { Color(red: r, green: g, blue: b) }
    var cgColor: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }
}

/// Everything that changes between looks. The board, marks, cards and buttons all draw from this.
struct Theme: Identifiable, Equatable, Sendable {
    enum Style: Sendable {
        case paper, glass, tiles, chalk, watercolor
        case patterns, night, atlas, quilt, neon, riso, blueprint, pixel, blossom, starlight
        case cats, dogs, llamas
    }

    let id: String
    let name: String
    let blurb: String
    let style: Style
    let scheme: ColorScheme
    let backgroundTop: RGB
    let backgroundBottom: RGB
    /// Text, icons and outlines.
    let ink: RGB
    /// Selected controls, progress and the main button.
    let accent: RGB
    let accentInk: RGB
    let card: Color
    /// One colour per region.
    let palette: [RGB]
    let fontDesign: Font.Design
    let clash = RGB(0xE03131)

    func region(_ index: Int) -> RGB {
        palette[index % palette.count]
    }

    var isLight: Bool { scheme == .light }

    /// Crosses and dots on the board.
    var mark: Color { isLight ? ink.color : .white }

    /// How strongly outlines of small shapes (level tiles) are drawn.
    var outlineOpacity: Double {
        switch style {
        case .paper: 1
        case .chalk: 0.8
        case .watercolor: 0.45
        case .glass, .tiles, .night: 0.35
        case .blossom: 0.7
        case .starlight: 0.4
        case .patterns, .riso: 1
        case .cats, .dogs, .llamas: 0.8
        case .atlas: 0.6
        case .quilt: 0.45
        case .neon: 0.5
        case .blueprint, .pixel: 0.8
        }
    }

    /// The flat color a cell has under its marks. Differs from the region color in the
    /// styles that tint it or print it thinly.
    func cellFill(_ index: Int) -> RGB {
        let base = region(index)
        switch style {
        case .patterns: return base.lighter(0.45)
        case .riso: return backgroundTop.mixed(with: base, 0.6)
        default: return base
        }
    }

    /// True where a texture runs under the marks, which then clear a patch around themselves.
    var clearsUnderMarks: Bool {
        style == .patterns || style == .blueprint || style == .riso
    }

    var background: LinearGradient {
        LinearGradient(colors: [backgroundTop.color, backgroundBottom.color], startPoint: .top, endPoint: .bottom)
    }

    static let paper = Theme(
        id: "paper", name: "Paper and ink", blurb: "Soft colors on warm paper",
        style: .paper, scheme: .light,
        backgroundTop: RGB(0xF3ECDF), backgroundBottom: RGB(0xEFE6D6),
        ink: RGB(0x2B2620), accent: RGB(0x2B2620), accentInk: RGB(0xF3ECDF),
        card: RGB(0xFBF6EC).color,
        palette: [
            0xDC917B, 0xE5BB69, 0xAABB8B, 0x7FA9A4, 0x8BA5C6, 0xB296BA, 0xE4ABA8, 0xCFBD9C,
            0x8D9B6C, 0xC98169, 0xA0B8CA, 0xD8C47C, 0x9C8FB0, 0xB7C6A6, 0xE0A070, 0x86A0A8,
        ].map(RGB.init),
        fontDesign: .default)

    static let glass = Theme(
        id: "glass", name: "Stained glass", blurb: "Jewel panes in dark leading",
        style: .glass, scheme: .dark,
        backgroundTop: RGB(0x241D58), backgroundBottom: RGB(0x0A0A1E),
        ink: RGB(0xF1EAD8), accent: RGB(0xE2BD6B), accentInk: RGB(0x1B1530),
        card: Color.white.opacity(0.07),
        palette: [
            0xC93A55, 0xE2902A, 0xD8BB2C, 0x35A773, 0x22A0AC, 0x3877D8, 0x6257D6, 0xA257CC,
            0xD85FA0, 0x86B93F, 0xBB6C40, 0x7790B3, 0x4FB8A0, 0xD1704A, 0x9AA83A, 0x5C8FE0,
        ].map(RGB.init),
        fontDesign: .serif)

    static let tiles = Theme(
        id: "tiles", name: "Enamel tiles", blurb: "Glossy tiles in a dark tray",
        style: .tiles, scheme: .dark,
        backgroundTop: RGB(0x2A3546), backgroundBottom: RGB(0x151B25),
        ink: RGB(0xEEF2F7), accent: RGB(0xFFD43B), accentInk: RGB(0x1A2029),
        card: RGB(0x303D50).color,
        palette: [
            0xFF6B6B, 0xFFA94D, 0xFFD43B, 0x69DB7C, 0x38D9A9, 0x4DABF7, 0x748FFC, 0xB197FC,
            0xF783AC, 0xA9E34B, 0xE599F7, 0x63E6BE, 0xFFC078, 0x91A7FF, 0xC0EB75, 0x66D9E8,
        ].map(RGB.init),
        fontDesign: .rounded)

    static let chalk = Theme(
        id: "chalk", name: "Blackboard", blurb: "Colored chalk on a slate board",
        style: .chalk, scheme: .dark,
        backgroundTop: RGB(0x2E3B36), backgroundBottom: RGB(0x222C28),
        ink: RGB(0xF3F0E7), accent: RGB(0xF4D874), accentInk: RGB(0x222C28),
        card: Color.white.opacity(0.06),
        palette: [
            0xF28FA0, 0xF6C177, 0xF3E38B, 0x9FDB9A, 0x7FD6C8, 0x8EC5F4, 0xB3A6F2, 0xE6A3E0,
            0xE9E4D4, 0xC9E07E, 0xF4A582, 0x9FB4C8, 0x6FCFA0, 0xD9B38C, 0xA5E3F0, 0xCF9FF0,
        ].map(RGB.init),
        fontDesign: .rounded)

    static let watercolor = Theme(
        id: "watercolor", name: "Watercolor", blurb: "Loose washes on white paper",
        style: .watercolor, scheme: .light,
        backgroundTop: RGB(0xFBF9F4), backgroundBottom: RGB(0xF3F0E8),
        ink: RGB(0x2E3A4F), accent: RGB(0x34587A), accentInk: RGB(0xFBF9F4),
        card: RGB(0xFFFEFB).color,
        palette: [
            0xD9596E, 0xF0934A, 0xF2C94C, 0x7DB36B, 0x3FA38C, 0x4FA3D9, 0x5B73D1, 0x9A6FCB,
            0xEE8FB0, 0xA9B34F, 0xC0714A, 0x7F95B0, 0x4FC1C0, 0xF2A98A, 0xB9A2E0, 0x8FC3EA,
        ].map(RGB.init),
        fontDesign: .serif)

    /// Every region has its own texture as well as its own color, so the board can be read
    /// without telling colors apart. The colors themselves follow the Okabe-Ito set.
    static let patterns = Theme(
        id: "patterns", name: "Patterns", blurb: "A texture for every region, made for color-blind play",
        style: .patterns, scheme: .light,
        backgroundTop: RGB(0xF7F7F4), backgroundBottom: RGB(0xEEEEEA),
        ink: RGB(0x1C1C1E), accent: RGB(0x0072B2), accentInk: RGB(0xFFFFFF),
        card: RGB(0xFFFFFF).color,
        palette: [
            0xE69F00, 0x56B4E9, 0x009E73, 0xF0E442, 0x0072B2, 0xD55E00, 0xCC79A7, 0x999999,
            0xC9A227, 0x8FD3F4, 0x66C2A5, 0xD9CF6B, 0x5E8CC9, 0xE58B5A, 0xE3A6C8, 0xBDBDBD,
        ].map(RGB.init),
        fontDesign: .default)

    static let night = Theme(
        id: "night", name: "Night ink", blurb: "Quiet colors on a dark page",
        style: .night, scheme: .dark,
        backgroundTop: RGB(0x18171C), backgroundBottom: RGB(0x101014),
        ink: RGB(0xE9E3D6), accent: RGB(0xE5C07B), accentInk: RGB(0x18171C),
        card: RGB(0x212026).color,
        palette: paper.palette.map { $0.darker(0.4) },
        fontDesign: .default)

    static let atlas = Theme(
        id: "atlas", name: "Atlas", blurb: "Countries on an old map",
        style: .atlas, scheme: .light,
        backgroundTop: RGB(0xEFE3C8), backgroundBottom: RGB(0xE6D7B5),
        ink: RGB(0x3B2F22), accent: RGB(0x8A3B2A), accentInk: RGB(0xF6EDD8),
        card: RGB(0xF6EDD8).color,
        palette: [
            0xE3A090, 0xE6CB6E, 0xA9C68A, 0x8FBDC0, 0xB9A2C8, 0xE6B074, 0xCDB98A, 0x8DB392,
            0xDE93A6, 0xBFCC72, 0xA3B0D8, 0xDBBE8C, 0x94C8AB, 0xD79FC0, 0xC4A570, 0x8AAED0,
        ].map(RGB.init),
        fontDesign: .serif)

    static let quilt = Theme(
        id: "quilt", name: "Quilt", blurb: "Stitched patches of cloth",
        style: .quilt, scheme: .light,
        backgroundTop: RGB(0xEDE6DA), backgroundBottom: RGB(0xE4DBCB),
        ink: RGB(0x4A3B35), accent: RGB(0xB5483F), accentInk: RGB(0xFBF5EA),
        card: RGB(0xF7F1E6).color,
        palette: [
            0xD9826B, 0xE8BC72, 0x9DB58A, 0x7FB0AE, 0x8AA7CC, 0xB893BC, 0xEBA9A6, 0xDCCDAE,
            0xB9C883, 0xCB8E6F, 0xA7C4D6, 0xEAD084, 0x9F96C2, 0xBCD3B2, 0xE9AE80, 0x93B6BA,
        ].map(RGB.init),
        fontDesign: .rounded)

    static let neon = Theme(
        id: "neon", name: "Neon", blurb: "Glowing tubes in the dark",
        style: .neon, scheme: .dark,
        backgroundTop: RGB(0x0E0D1A), backgroundBottom: RGB(0x06060C),
        ink: RGB(0xEDEBFF), accent: RGB(0xFF4FD8), accentInk: RGB(0x0E0D1A),
        card: Color.white.opacity(0.05),
        palette: [
            0xFF3B6B, 0xFF8A1F, 0xFFE03B, 0x4DFF7A, 0x1FFFD2, 0x2FB8FF, 0x6A6BFF, 0xC55CFF,
            0xFF5CCB, 0xB6FF3B, 0xFF6A4D, 0x7FD0FF, 0x3BFFA8, 0xFFB86B, 0xA08BFF, 0x5CFFF0,
        ].map(RGB.init),
        fontDesign: .rounded)

    static let riso = Theme(
        id: "riso", name: "Risograph", blurb: "Halftone inks, a little off register",
        style: .riso, scheme: .light,
        backgroundTop: RGB(0xF4EFE6), backgroundBottom: RGB(0xEDE7DB),
        ink: RGB(0x23233B), accent: RGB(0x2B4BBD), accentInk: RGB(0xF4EFE6),
        card: RGB(0xFBF8F1).color,
        palette: [
            0xFF48B0, 0x0078BF, 0xFFE800, 0x00A95C, 0xFF6C2F, 0x765BA7, 0x88898A, 0xF15060,
            0x62A8E5, 0x9BC53D, 0xFFB511, 0x914E72, 0x5EC8E5, 0xFF8E91, 0x4982CF, 0x82D8D5,
        ].map(RGB.init),
        fontDesign: .default)

    /// The regions are shades of one blue; the hatching tells them apart.
    static let blueprint = Theme(
        id: "blueprint", name: "Blueprint", blurb: "White line work on drafting blue",
        style: .blueprint, scheme: .dark,
        backgroundTop: RGB(0x1F4E8C), backgroundBottom: RGB(0x173B6E),
        ink: RGB(0xEAF2FF), accent: RGB(0xFFC857), accentInk: RGB(0x173B6E),
        card: Color.white.opacity(0.07),
        palette: [
            0x2A5FA8, 0x1B4079, 0x3A74BF, 0x234E8F, 0x2F6F9F, 0x1A3766, 0x4380C9, 0x27598F,
            0x356BB5, 0x1F4A85, 0x2B7A9E, 0x193E73, 0x3D6FC4, 0x245C96, 0x2E65A0, 0x1D447E,
        ].map(RGB.init),
        fontDesign: .monospaced)

    static let pixel = Theme(
        id: "pixel", name: "Pixel", blurb: "Chunky blocks from an old console",
        style: .pixel, scheme: .dark,
        backgroundTop: RGB(0x1D1F33), backgroundBottom: RGB(0x15172A),
        ink: RGB(0xF4F4F4), accent: RGB(0xFFD166), accentInk: RGB(0x15172A),
        card: RGB(0x2B2E4A).color,
        palette: [
            0xE0475C, 0xF08A3C, 0xF7D148, 0x6BC85A, 0x2FA98C, 0x3F8FE0, 0x5A5FD6, 0x9B5DE5,
            0xF078B0, 0xA4D455, 0xB86B4B, 0x7DA2C8, 0x45C4C0, 0xF2A65A, 0x8E8CF0, 0x58D0F0,
        ].map(RGB.init),
        fontDesign: .monospaced)

    /// Pink first, with the greens, yellows and blues of a flower bed between the pinks so
    /// that neighbouring regions stay easy to tell apart.
    static let blossom = Theme(
        id: "blossom", name: "Blossom", blurb: "Pink petals and little flowers",
        style: .blossom, scheme: .light,
        backgroundTop: RGB(0xFFEAF2), backgroundBottom: RGB(0xFFD9E7),
        ink: RGB(0x8A2C5E), accent: RGB(0xF2569B), accentInk: RGB(0xFFFFFF),
        card: RGB(0xFFF8FB).color,
        palette: [
            0xFF8FB8, 0xA9E0B4, 0xFFD27A, 0xC3A6F0, 0xFFB3A7, 0x9FD8F0, 0xE56FA6, 0xFFC1D9,
            0xBFE3A0, 0xE7A1E0, 0xF7A072, 0x8FD9C8, 0xFF6F91, 0xFFE3A3, 0xD98AC0, 0xF2C6F7,
        ].map(RGB.init),
        fontDesign: .rounded)

    static let starlight = Theme(
        id: "starlight", name: "Starlight", blurb: "Constellations in a night sky",
        style: .starlight, scheme: .dark,
        backgroundTop: RGB(0x0D1236), backgroundBottom: RGB(0x05071A),
        ink: RGB(0xF1EEFF), accent: RGB(0xFFD98A), accentInk: RGB(0x0D1236),
        card: Color.white.opacity(0.06),
        palette: [
            0x3B4CCA, 0x8A3FB8, 0x1F8A8A, 0xB23A7A, 0x2F78B8, 0x5B3FA0, 0x1F7A5A, 0xA8563A,
            0x8A2F5F, 0x3F8FA8, 0x6A55D0, 0xA04890, 0x2A5FA0, 0x4F8F6A, 0x8F6A2F, 0x5F6FB8,
        ].map(RGB.init),
        fontDesign: .serif)

    static let cats = Theme(
        id: "cats", name: "Cats", blurb: "Tabby stripes, fish and balls of yarn",
        style: .cats, scheme: .light,
        backgroundTop: RGB(0xF4EEF8), backgroundBottom: RGB(0xE8DFF0),
        ink: RGB(0x352A45), accent: RGB(0xF09A4C), accentInk: RGB(0x2A2038),
        card: RGB(0xFDFAFF).color,
        palette: [
            0xF0A25C, 0xB9A5DC, 0xA5D6BE, 0xF6DDB0, 0x9CC4E4, 0xF0A3B0, 0xF3D36B, 0x6FB3B0,
            0xC39A78, 0x8F9EDB, 0xBFCB8A, 0xEE8872, 0xB5B3BF, 0xDDB0DA, 0xF9C6A0, 0x8FA3B5,
        ].map(RGB.init),
        fontDesign: .rounded)

    static let dogs = Theme(
        id: "dogs", name: "Dogs", blurb: "Bones, tennis balls and a leather leash",
        style: .dogs, scheme: .light,
        backgroundTop: RGB(0xEEF4DF), backgroundBottom: RGB(0xDDE9C6),
        ink: RGB(0x4A2F1D), accent: RGB(0x2C6CA8), accentInk: RGB(0xFFFFFF),
        card: RGB(0xFFFCF3).color,
        palette: [
            0xA3CC7A, 0xD9AE7C, 0x8EC3E8, 0xF0C057, 0xE98A73, 0xF2E2BC, 0x7F9AD0, 0x82CCC0,
            0xB98562, 0xF0AFBE, 0xDADF6A, 0xB7A4D8, 0xF2A45F, 0xA9B8C4, 0x8FA868, 0xB9DDEB,
        ].map(RGB.init),
        fontDesign: .rounded)

    static let llamas = Theme(
        id: "llamas", name: "Llamas", blurb: "Bright mountain weaving with pompoms",
        style: .llamas, scheme: .light,
        backgroundTop: RGB(0xFBF0DD), backgroundBottom: RGB(0xF5E1C2),
        ink: RGB(0x4A2140), accent: RGB(0xC2247A), accentInk: RGB(0xFFFFFF),
        card: RGB(0xFFFAF0).color,
        palette: [
            0xE8699F, 0x45BDB7, 0xF7B947, 0x86C264, 0xA57ACF, 0xF58F50, 0x69B4E6, 0xF3DFB8,
            0xF28585, 0x4E9BB1, 0xC9D866, 0xCDA9E5, 0xD07A5A, 0x7C8ADB, 0xDDBB84, 0x92DDBE,
        ].map(RGB.init),
        fontDesign: .rounded)

    static let all = [paper, night, patterns, watercolor, blossom, atlas, cats, dogs, llamas, quilt, riso, chalk, glass, tiles, neon, starlight, blueprint, pixel]

    static func named(_ id: String) -> Theme {
        all.first { $0.id == id } ?? paper
    }
}

extension EnvironmentValues {
    @Entry var theme: Theme = .paper
}

// MARK: - Shared pieces

/// The crown used for queens everywhere in the app.
struct CrownShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Drawn on a 24-unit grid, centred in the rectangle.
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12.6 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: ox + x * s, y: oy + y * s)
        }
        var path = Path()
        path.move(to: p(3, 17.5))
        for point in [p(1.8, 7.2), p(7.6, 11.6), p(12, 3.6), p(16.4, 11.6), p(22.2, 7.2), p(21, 17.5)] {
            path.addLine(to: point)
        }
        path.closeSubpath()
        path.addRect(CGRect(x: ox + 4 * s, y: oy + 19.2 * s, width: 16 * s, height: 2.4 * s))
        return path
    }
}

/// The crown as blocks, for the Pixel theme.
struct PixelCrownShape: Shape {
    private static let rows = [
        "X....X....X",
        "XX..XXX..XX",
        "XX..XXX..XX",
        "XXXXXXXXXXX",
        "XXXXXXXXXXX",
        ".XXXXXXXXX.",
        "...........",
        ".XXXXXXXXX.",
        ".XXXXXXXXX.",
    ].map(Array.init)

    func path(in rect: CGRect) -> Path {
        let rows = Self.rows
        let block = min(rect.width / CGFloat(rows[0].count), rect.height / CGFloat(rows.count))
        let ox = rect.midX - block * CGFloat(rows[0].count) / 2, oy = rect.midY - block * CGFloat(rows.count) / 2
        var path = Path()
        for (y, row) in rows.enumerated() {
            for (x, mark) in row.enumerated() where mark == "X" {
                path.addRect(CGRect(x: ox + CGFloat(x) * block, y: oy + CGFloat(y) * block, width: block, height: block))
            }
        }
        return path
    }
}

/// A regular hexagon with a point at the top, filling the rectangle's height.
struct HexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.height / 2, rect.width / 3.0.squareRoot())
        var path = Path()
        for i in 0..<6 {
            let angle = CGFloat.pi / 180 * CGFloat(60 * i + 30)
            let point = CGPoint(x: rect.midX + radius * cos(angle), y: rect.midY + radius * sin(angle))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// The card background of the current theme, for example an ink outline with a hard shadow
/// on paper, a chalk outline on the blackboard, a stitched edge on the quilt.
struct ThemedCard: ViewModifier {
    @Environment(\.theme) private var theme
    var radius: CGFloat = 14
    var filled: Color?

    func body(content: Content) -> some View {
        // Drafting and pixel art have square corners.
        let radius: CGFloat = switch theme.style {
        case .pixel: 0
        case .blueprint: min(radius, 3)
        default: radius
        }
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let fill = filled ?? theme.card
        let ink = theme.ink.color
        switch theme.style {
        case .paper:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink, lineWidth: 1.6))
                .background(shape.fill(ink).offset(x: 3, y: 3))
        case .glass:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(theme.accent.color.opacity(0.4), lineWidth: 1))
        case .tiles:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                .background(shape.fill(Color.black.opacity(0.55)).offset(y: 3))
        case .chalk:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink.opacity(0.85), lineWidth: 1.5))
        case .watercolor:
            content
                .background(shape.fill(fill).shadow(color: ink.opacity(0.16), radius: 5, y: 2))
                .overlay(shape.strokeBorder(ink.opacity(0.22), lineWidth: 1))
        case .patterns:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink, lineWidth: 2))
        case .night:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink.opacity(0.16), lineWidth: 1))
        case .atlas:
            // A double rule, like the frame of a map.
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink.opacity(0.8), lineWidth: 1.2))
                .overlay(RoundedRectangle(cornerRadius: max(0, radius - 3), style: .continuous)
                    .strokeBorder(ink.opacity(0.3), lineWidth: 0.8).padding(3))
        case .quilt:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink.opacity(0.3), lineWidth: 1))
                .overlay(RoundedRectangle(cornerRadius: max(0, radius - 4), style: .continuous)
                    .strokeBorder(ink.opacity(0.5), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [5, 4])).padding(4))
        case .neon:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(theme.accent.color, lineWidth: 1.5)
                    .shadow(color: theme.accent.color.opacity(0.9), radius: 5))
        case .riso:
            // The second ink lands a little to one side of the first.
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink, lineWidth: 1.6))
                .background(shape.fill(theme.region(0).color.opacity(0.85)).offset(x: 3, y: 3))
        case .blueprint:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink.opacity(0.9), lineWidth: 1))
        case .pixel:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink, lineWidth: 2))
                .background(shape.fill(Color.black.opacity(0.6)).offset(x: 4, y: 4))
        case .blossom:
            content
                .background(shape.fill(fill).shadow(color: theme.accent.color.opacity(0.28), radius: 6, y: 3))
                .overlay(shape.strokeBorder(theme.accent.color.opacity(0.6), lineWidth: 1.5))
        case .cats:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink, lineWidth: 1.6))
                .background(shape.fill(theme.region(1).color).offset(y: 3))
        case .dogs:
            // Leather, stitched along the inside of its edge.
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(ink, lineWidth: 1.8))
                .overlay(RoundedRectangle(cornerRadius: max(0, radius - 4), style: .continuous)
                    .strokeBorder(theme.region(1).color, style: StrokeStyle(lineWidth: 1.1, lineCap: .butt, dash: [5, 3])).padding(4))
        case .llamas:
            // Striped like the edge of a blanket.
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(theme.region(2).color, lineWidth: 4))
                .overlay(shape.strokeBorder(ink, lineWidth: 1.6))
        case .starlight:
            content
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(theme.accent.color.opacity(0.45), lineWidth: 1))
        }
    }
}

extension View {
    func themedCard(radius: CGFloat = 14, filled: Color? = nil) -> some View {
        modifier(ThemedCard(radius: radius, filled: filled))
    }
}

/// The main call-to-action button.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(theme.accentInk.color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .themedCard(filled: theme.accent.color)
            .opacity(isEnabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A square control under the board: icon above, label below.
struct ToolButton: View {
    @Environment(\.theme) private var theme
    let title: String
    let symbol: String
    var isOn = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(isOn ? theme.accentInk.color : theme.ink.color)
                    .frame(width: 50, height: 50)
                    .themedCard(radius: theme.style == .glass ? 25 : 13, filled: isOn ? theme.accent.color : nil)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(theme.ink.color.opacity(0.8))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

func formatTime(_ seconds: TimeInterval) -> String {
    let total = Int(seconds)
    return total >= 3600
        ? String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
        : String(format: "%d:%02d", total / 60, total % 60)
}
