import SwiftUI
import PuzzleCore

/// How to play: the rules with small example boards, the gestures, and the tools.
struct RulesView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(Library.self) private var library
    @State private var examples = Examples()

    #if os(macOS)
    private let tap = "Click"
    #else
    private let tap = "Tap"
    #endif

    var body: some View {
        ThemedPage {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("How to play").font(.title.weight(.bold))
                        Spacer()
                        #if !os(macOS)
                        Button("Done") { dismiss() }
                            .font(.headline)
                            .buttonStyle(.plain)
                        #endif
                    }

                    section("The rules") {
                        Text("Place queens on the board so that:")
                        numbered([
                            "Every row has exactly one queen.",
                            "Every column has exactly one queen.",
                            "Every colored region has exactly one queen.",
                            "No two queens touch, not even at a corner.",
                        ])
                        figures(
                            examples.squareStart, "One queen rules out its row, its column, its region and the cells around it.",
                            examples.squareSolved, "A finished board.")
                    }

                    section("Hexagon boards") {
                        Text("The same rules, except that lines run in three directions instead of rows and columns. Every line, in each direction, has exactly one queen.")
                        figures(
                            examples.hexStart, "One queen rules out its three lines, its region and the six cells around it.",
                            examples.hexSolved, "A finished board.")
                    }

                    section("Marking the board") {
                        bullet("hand.tap", "\(tap) a cell once to cross it out, again to place a queen, and a third time to clear it.")
                        bullet("hand.draw", "Drag across cells to cross out several at once.")
                        bullet("hand.tap.fill", "Press and hold to place a queen straight away.")
                        bullet("exclamationmark.circle", "Queens that break a rule turn red.")
                        bullet("circle.grid.cross", "Auto-cross marks the cells each queen rules out with a dot, and removes the dots when the queen is removed. You can turn it off in Settings.")
                    }

                    section("The tools") {
                        bullet("arrow.uturn.backward", "Undo takes back your last move.")
                        bullet("eraser", "Reset clears the board. Undo brings it back.")
                        bullet("lightbulb", "Hint shows the next step and explains it. If something on the board is wrong, it points that out first and can take you back to when the board was last right.")
                        bullet("scope", "Lines lights up what a cell shares with the rest of the board: \(tap.lowercased()) a cell for its lines and region, or the edge of the board for a single line. Turn it off to go on marking.")
                        bullet("checkmark.circle", "Check tells you whether everything on the board is right so far, without giving the next step away. If something is wrong, it can show you what, or take you back to when the board was last right.")
                    }

                    section("No guessing") {
                        Text("Every puzzle has exactly one solution, and the next step can always be found by reasoning. You never need to guess.")
                    }
                }
                .font(.subheadline)
                .padding(22)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear { examples.load(from: library) }
    }

    // MARK: Pieces

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content()
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
    }

    private func numbered(_ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(theme.accentInk.color)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(theme.accent.color))
                    Text(line)
                }
            }
        }
    }

    private func bullet(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(text)
        }
    }

    /// Two example boards side by side, each with a caption.
    @ViewBuilder private func figures(_ first: GameSession?, _ firstCaption: String, _ second: GameSession?, _ secondCaption: String) -> some View {
        if let first, let second {
            HStack(alignment: .top, spacing: 14) {
                figure(first, firstCaption)
                figure(second, secondCaption)
            }
            .padding(.top, 4)
        }
    }

    private func figure(_ session: GameSession, _ caption: String) -> some View {
        VStack(spacing: 6) {
            BoardView(session: session)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            Text(caption)
                .font(.caption)
                .multilineTextAlignment(.center)
                .opacity(0.75)
        }
        .frame(maxWidth: .infinity)
    }
}

/// The example boards: the smallest square and hexagon puzzles of the first pack, once with
/// a single queen and once solved.
@MainActor
private struct Examples {
    var squareStart: GameSession?
    var squareSolved: GameSession?
    var hexStart: GameSession?
    var hexSolved: GameSession?

    mutating func load(from library: Library) {
        guard squareStart == nil, let levels = library.shelves.first?.pack.levels else { return }
        func smallest(_ geometry: PuzzleCore.Layout.Kind) -> Level? {
            levels.filter { $0.geometry == geometry }.min { $0.size < $1.size }
        }
        if let level = smallest(.square) {
            squareStart = Self.session(level, solved: false)
            squareSolved = Self.session(level, solved: true)
        }
        if let level = smallest(.hex) {
            hexStart = Self.session(level, solved: false)
            hexSolved = Self.session(level, solved: true)
        }
    }

    private static func session(_ level: Level, solved: Bool) -> GameSession? {
        // The finished board is shown without the dots, so only the queens are on it.
        guard let session = GameSession(packID: "", level: level, record: LevelRecord(), autoCross: !solved) else { return nil }
        let queens = level.solutionCells(in: session.puzzle.layout)
        if solved {
            queens.forEach(session.toggleQueen)
        } else {
            // The queen nearest the middle shows the most of what a queen rules out.
            let centre = CGPoint(x: session.geometry.bounds.midX, y: session.geometry.bounds.midY)
            func distance(_ cell: Int) -> CGFloat {
                hypot(session.geometry.centers[cell].x - centre.x, session.geometry.centers[cell].y - centre.y)
            }
            if let middle = queens.min(by: { distance($0) < distance($1) }) {
                session.toggleQueen(middle)
            }
        }
        return session
    }
}

/// Shows the rules: as a sheet on iPhone and iPad, in its own window on the Mac so it can
/// stay open beside the board.
struct RulesPresenter: ViewModifier {
    @Binding var isPresented: Bool
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif

    func body(content: Content) -> some View {
        #if os(macOS)
        content.onChange(of: isPresented) { _, show in
            if show {
                openWindow(id: RulesPresenter.windowID)
                isPresented = false
            }
        }
        #else
        content.sheet(isPresented: $isPresented) { RulesView() }
        #endif
    }

    static let windowID = "rules"
}

extension View {
    func rules(isPresented: Binding<Bool>) -> some View {
        modifier(RulesPresenter(isPresented: isPresented))
    }
}
