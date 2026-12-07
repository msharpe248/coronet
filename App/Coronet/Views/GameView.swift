import SwiftUI
import Combine
import PuzzleCore

/// One puzzle: the board, a line of status or a hint, and three controls.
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
                            .frame(width: 300)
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
    }

    // MARK: Pieces

    /// A fixed-height slot under the board, so the board never jumps when a hint appears.
    @ViewBuilder private func messageArea(_ session: GameSession) -> some View {
        ZStack {
            if let hint = session.hint {
                HStack(alignment: .center, spacing: 10) {
                    Text(hint.message)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Apply") {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) { session.applyHint() }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.accentInk.color)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(theme.accent.color))
                    .buttonStyle(.plain)
                    Button("Dismiss hint", systemImage: "xmark") { session.hint = nil }
                        .labelStyle(.iconOnly)
                        .font(.footnote.weight(.bold))
                        .buttonStyle(.plain)
                        .opacity(0.6)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .themedCard()
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else if !session.solved {
                Text("\(session.queenCount) of \(session.queensNeeded) queens")
                    .font(.footnote)
                    .opacity(0.7)
            }
        }
        .frame(maxWidth: 560, minHeight: 78)
        .animation(.easeOut(duration: 0.18), value: session.hint)
    }

    @ViewBuilder private func controls(_ session: GameSession) -> some View {
        if session.solved {
            solvedPanel(session)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            HStack {
                Spacer()
                ToolButton(title: "Undo", symbol: "arrow.uturn.backward") {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) { session.undo() }
                }
                .opacity(session.canUndo ? 1 : 0.45)
                Spacer()
                ToolButton(title: "Reset", symbol: "eraser") {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) { session.reset() }
                }
                .opacity(session.canReset ? 1 : 0.45)
                Spacer()
                ToolButton(title: "Hint", symbol: "lightbulb") {
                    session.requestHint()
                }
                Spacer()
                ToolButton(title: "Auto-cross", symbol: "circle.grid.cross", isOn: autoCross) {
                    autoCross.toggle()
                }
                Spacer()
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
        session = GameSession(packID: packID, level: level, record: record, autoCross: autoCross)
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
        if defaults.bool(forKey: "debugHint") {
            session?.requestHint()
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
