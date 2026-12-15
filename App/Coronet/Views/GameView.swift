import SwiftUI
import Combine
import PuzzleCore

/// One puzzle: the board, a line of status or a hint, and a row of tools.
struct GameView: View {
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(Library.self) private var library
    @Environment(ProgressStore.self) private var progress
    @Environment(GameCenterManager.self) private var gameCenter
    @Environment(\.settingsShown) private var settingsShown
    let packID: String
    let index: Int
    @Binding var path: [Route]

    @AppStorage("autoCross") private var autoCross = true
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("showMistakes") private var showMistakes = false
    @State private var session: GameSession?
    @State private var showRules = false
    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var shelf: Library.Shelf? { library.shelf(packID) }

    var body: some View {
        ThemedPage {
            if let session {
                GeometryReader { proxy in
                    if proxy.size.width > proxy.size.height * 1.1 {
                        // Wide windows: controls sit beside the board.
                        HStack(spacing: 28) {
                            BoardView(session: session)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                            VStack(spacing: 18) {
                                Spacer()
                                messageArea(session)
                                controls(session)
                                Spacer()
                            }
                            .frame(width: 330)
                        }
                        .padding(24)
                    } else {
                        VStack(spacing: 10) {
                            Spacer(minLength: 0)
                            BoardView(session: session)
                                .padding(.horizontal, 10)
                                .frame(maxWidth: 780)
                            messageArea(session)
                                .padding(.horizontal, 18)
                            Spacer(minLength: 0)
                            controls(session)
                                .padding(.horizontal, 18)
                                .padding(.bottom, 10)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        #if os(macOS)
        // The Mac title bar has its own place for a title and subtitle.
        .navigationTitle(shelf?.entry.name ?? "")
        .navigationSubtitle("Puzzle \(index + 1) of \(shelf?.pack.levels.count ?? 0)")
        #endif
        .toolbar {
            #if !os(macOS)
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text(shelf?.entry.name ?? "").font(.headline)
                    Text("Puzzle \(index + 1) of \(shelf?.pack.levels.count ?? 0)")
                        .font(.caption)
                        .opacity(0.7)
                }
                .foregroundStyle(theme.ink.color)
            }
            #endif
            if showTimer, let session {
                ToolbarItem(placement: .primaryAction) {
                    Text(formatTime(session.elapsed))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(theme.ink.color.opacity(0.8))
                        .accessibilityLabel("Time \(formatTime(session.elapsed))")
                }
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button("How to play", systemImage: "questionmark.circle") { showRules = true }
                SettingsButton()
            }
        }
        .rules(isPresented: $showRules)
        .onAppear(perform: start)
        .onDisappear(perform: save)
        .onReceive(clock) { _ in
            // The clock stops while the player is choosing a theme.
            if let session, !session.solved, scenePhase == .active, !settingsShown.wrappedValue {
                session.elapsed += 1
            }
        }
        .onChange(of: session?.savedMarks) { _, _ in save() }
        .onChange(of: session?.solved) { _, solved in
            if solved == true { recordSolved() }
        }
        .onChange(of: autoCross) { _, value in
            withAnimation { session?.autoCross = value }
        }
        .onChange(of: showMistakes) { _, value in
            withAnimation { session?.showMistakes = value }
        }
    }

    // MARK: Pieces

    /// A slot under the board with a minimum height, so the board does not jump when a short
    /// hint appears.
    @ViewBuilder private func messageArea(_ session: GameSession) -> some View {
        ZStack {
            if let hint = session.hint {
                hintCard(hint, session)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .themedCard()
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else if session.linesOn {
                Text("\(touchWord) a cell to light up its lines and region, or the edge of the board for a single line.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(0.7)
            } else if !session.solved {
                Text("\(session.queenCount) of \(session.queensNeeded) queens")
                    .font(.footnote)
                    .opacity(0.7)
            }
        }
        .frame(maxWidth: 560, minHeight: 78)
        .animation(.easeOut(duration: 0.18), value: session.hint)
        .animation(.easeOut(duration: 0.18), value: session.linesOn)
    }

    #if os(macOS)
    private let touchWord = "Click"
    #else
    private let touchWord = "Touch"
    #endif

    /// A hint with one thing to do keeps its button beside the text. With more, the buttons
    /// go on a row of their own under it.
    @ViewBuilder private func hintCard(_ hint: Hint, _ session: GameSession) -> some View {
        let message = Text(hint.message)
            .font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        let dismiss = Button("Dismiss hint", systemImage: "xmark") { session.hint = nil }
            .labelStyle(.iconOnly)
            .font(.footnote.weight(.bold))
            .buttonStyle(.plain)
            .opacity(0.6)
        if hint.choices.count <= 1 {
            HStack(alignment: .center, spacing: 10) {
                message
                if let choice = hint.choices.first {
                    choiceButton(choice, session, prominent: true)
                }
                dismiss
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    message
                    dismiss
                }
                HStack(spacing: 8) {
                    ForEach(Array(hint.choices.enumerated()), id: \.offset) { index, choice in
                        choiceButton(choice, session, prominent: index == 0)
                    }
                }
            }
        }
    }

    private func choiceButton(_ choice: Hint.Choice, _ session: GameSession, prominent: Bool) -> some View {
        Button(choice.title) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) { session.apply(choice.action) }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(prominent ? theme.accentInk.color : theme.ink.color)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background {
            if prominent {
                Capsule().fill(theme.accent.color)
            } else {
                Capsule().strokeBorder(theme.ink.color.opacity(0.45), lineWidth: 1.2)
            }
        }
        .contentShape(Capsule())
        .buttonStyle(.plain)
    }

    @ViewBuilder private func controls(_ session: GameSession) -> some View {
        if session.solved {
            solvedPanel(session)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            HStack(spacing: 0) {
                Spacer(minLength: 2)
                ToolButton(title: "Undo", symbol: "arrow.uturn.backward") {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) { session.undo() }
                }
                .opacity(session.canUndo ? 1 : 0.45)
                Spacer(minLength: 2)
                ToolButton(title: "Reset", symbol: "eraser") {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) { session.reset() }
                }
                .opacity(session.canReset ? 1 : 0.45)
                Spacer(minLength: 2)
                ToolButton(title: "Hint", symbol: "lightbulb") {
                    session.requestHint()
                }
                Spacer(minLength: 2)
                ToolButton(title: "Lines", symbol: "scope", isOn: session.linesOn) {
                    session.setLines(!session.linesOn)
                }
                Spacer(minLength: 2)
                ToolButton(title: "Check", symbol: "checkmark.circle") {
                    session.check()
                }
                Spacer(minLength: 2)
            }
            .frame(maxWidth: 420)
        }
    }

    private func solvedPanel(_ session: GameSession) -> some View {
        let count = shelf?.pack.levels.count ?? 0
        let best = progress.record(pack: packID, level: session.level.id).bestTime
        return VStack(spacing: 12) {
            VStack(spacing: 2) {
                Text("Solved")
                    .font(.title2.weight(.bold))
                Text("Time \(formatTime(session.elapsed))" + (best.map { " · Best \(formatTime($0))" } ?? ""))
                    .font(.footnote)
                    .opacity(0.7)
            }
            if index + 1 < count {
                Button("Next puzzle") {
                    path[path.count - 1] = .level(pack: packID, index: index + 1)
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Back to the pack") { path.removeLast() }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .frame(maxWidth: 420)
    }

    // MARK: Lifecycle

    private func start() {
        guard session == nil, let shelf, shelf.pack.levels.indices.contains(index) else { return }
        let level = shelf.pack.levels[index]
        let record = progress.record(pack: packID, level: level.id)
        session = GameSession(packID: packID, level: level, record: record, autoCross: autoCross, showMistakes: showMistakes)
        #if DEBUG
        let defaults = UserDefaults.standard
        if defaults.integer(forKey: "debugQueens") > 0 {
            session?.debugFill(queens: defaults.integer(forKey: "debugQueens"), crosses: 2)
        }
        if let crosses = defaults.string(forKey: "debugCrosses") {
            session?.debugCross(crosses.split(separator: ",").compactMap { Int($0) })
        }
        if defaults.double(forKey: "debugElapsed") > 0 {
            session?.elapsed = defaults.double(forKey: "debugElapsed")
        }
        // Taps the listed cells in order, so the moves are in the undo history.
        if let taps = defaults.string(forKey: "debugTaps") {
            taps.split(separator: ",").compactMap { Int($0) }.forEach { session?.tap($0) }
        }
        if defaults.bool(forKey: "debugHint") {
            session?.requestHint()
        }
        if defaults.bool(forKey: "debugCheck") {
            session?.check()
        }
        // Presses buttons of the hint, counted from 1: "2", or "1,1" for one and then one of
        // what that leads to.
        for press in (defaults.string(forKey: "debugChoice") ?? "").split(separator: ",").compactMap({ Int($0) }) {
            if let choices = session?.hint?.choices, choices.indices.contains(press - 1) {
                session?.apply(choices[press - 1].action)
            }
        }
        // "on", "cell:12" or "line:0:3" (family, then index).
        if let lines = defaults.string(forKey: "debugLines") {
            let parts = lines.split(separator: ":").map(String.init)
            let numbers = parts.dropFirst().compactMap { Int($0) }
            switch (parts.first, numbers.count) {
            case ("cell", 1): session?.debugLines(.cell(numbers[0]))
            case ("line", 2): session?.debugLines(.line(UnitRef(family: numbers[0], index: numbers[1])))
            default: session?.debugLines(nil)
            }
        }
        #endif
    }

    private func save() {
        guard let session, !session.solved else { return }
        progress.update(pack: packID, level: session.level.id) { record in
            record.marks = session.savedMarks
            record.elapsed = session.elapsed
            record.hints = session.hintsUsed
        }
    }

    private func recordSolved() {
        guard let session, let shelf else { return }
        progress.update(pack: packID, level: session.level.id) { record in
            record.solved = true
            record.bestTime = min(record.bestTime ?? .infinity, session.elapsed)
            record.marks = nil
            record.elapsed = nil
        }
        gameCenter.reportSolved(total: progress.totalSolved)
        gameCenter.reportPack(id: packID, solved: progress.solvedCount(in: shelf.pack), of: shelf.pack.levels.count)
    }
}
