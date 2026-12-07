import SwiftUI
import PuzzleCore

/// The home screen: every pack, how far along it is, and the unlock button.
struct PacksView: View {
    @Environment(\.theme) private var theme
    @Environment(Library.self) private var library
    @Environment(ProgressStore.self) private var progress
    @Environment(PurchaseManager.self) private var purchases
    @Environment(GameCenterManager.self) private var gameCenter
    @Environment(\.settingsShown) private var settingsShown
    @Binding var path: [Route]

    @State private var showPaywall = false
    @State private var showRules = false

    var body: some View {
        ThemedPage {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(AppInfo.name)
                            .font(.largeTitle.weight(.bold))
                        Text("\(library.shelves.count) packs · \(progress.totalSolved) of \(library.totalLevels) solved")
                            .font(.subheadline)
                            .opacity(0.7)
                    }
                    .padding(.bottom, 6)

                    ForEach(library.shelves) { shelf in
                        let locked = !shelf.isFree && !purchases.isUnlocked
                        Button {
                            if locked { showPaywall = true } else { path.append(.pack(shelf.id)) }
                        } label: {
                            PackCard(shelf: shelf, solved: progress.solvedCount(in: shelf.pack), locked: locked)
                        }
                        .buttonStyle(.plain)
                    }

                    if !purchases.isUnlocked, library.shelves.contains(where: { !$0.isFree }) {
                        Button("Unlock all packs") { showPaywall = true }
                            .buttonStyle(PrimaryButtonStyle())
                            .padding(.top, 10)
                    }
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if gameCenter.isSignedIn {
                    Button("Game Center", systemImage: "trophy") { gameCenter.showDashboard() }
                }
                Button("How to play", systemImage: "questionmark.circle") { showRules = true }
                SettingsButton()
            }
        }
        .rules(isPresented: $showRules)
        .sheet(isPresented: $showPaywall) { PaywallView() }
        #if DEBUG
        .onAppear {
            // `-debugSheet settings`, `paywall` or `rules` opens a sheet at launch, for screenshots.
            switch UserDefaults.standard.string(forKey: "debugSheet") {
            case "settings": settingsShown.wrappedValue = true
            case "rules": showRules = true
            case "paywall": showPaywall = true
            default: break
            }
        }
        #endif
    }
}

private struct PackCard: View {
    @Environment(\.theme) private var theme
    let shelf: Library.Shelf
    let solved: Int
    let locked: Bool

    var body: some View {
        let total = shelf.pack.levels.count
        let hexagons = shelf.pack.levels.allSatisfy { $0.geometry == .hex }
        HStack(spacing: 14) {
            ZStack {
                if hexagons {
                    HexagonShape().stroke(theme.ink.color, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                } else {
                    RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(theme.ink.color, lineWidth: 2)
                        .padding(3)
                }
                CrownShape().fill(theme.ink.color).frame(width: 20, height: 20)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                Text(shelf.entry.name)
                    .font(.headline)
                Text("\(total) puzzles · \(shelf.entry.subtitle)")
                    .font(.footnote)
                    .opacity(0.7)
                if !locked {
                    ProgressView(value: Double(solved), total: Double(max(total, 1)))
                        .tint(theme.accent.color)
                        .padding(.top, 3)
                        .accessibilityLabel("\(solved) of \(total) solved")
                }
            }
            Spacer(minLength: 0)
            if locked {
                Image(systemName: "lock.fill").opacity(0.55)
            } else if shelf.isFree {
                Text("Free")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accentInk.color)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.accent.color))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
        .contentShape(Rectangle())
    }
}

/// The levels of one pack. Square puzzles show as squares, hexagon puzzles as hexagons.
struct PackDetailView: View {
    @Environment(\.theme) private var theme
    @Environment(Library.self) private var library
    @Environment(ProgressStore.self) private var progress
    let packID: String
    @Binding var path: [Route]
    @State private var showRules = false

    var body: some View {
        ThemedPage {
            if let shelf = library.shelf(packID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        let solved = progress.solvedCount(in: shelf.pack)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(shelf.entry.name).font(.largeTitle.weight(.bold))
                            Text("\(solved) of \(shelf.pack.levels.count) solved")
                                .font(.subheadline)
                                .opacity(0.7)
                        }
                        if let next = progress.nextUnsolved(in: shelf.pack) {
                            Button(solved == 0 ? "Start" : "Continue with puzzle \(next + 1)") {
                                path.append(.level(pack: packID, index: next))
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 54), spacing: 10)], spacing: 10) {
                            ForEach(Array(shelf.pack.levels.enumerated()), id: \.element.id) { index, level in
                                Button {
                                    path.append(.level(pack: packID, index: index))
                                } label: {
                                    LevelTile(level: level, record: progress.record(pack: packID, level: level.id))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("How to play", systemImage: "questionmark.circle") { showRules = true }
                SettingsButton()
            }
        }
        .rules(isPresented: $showRules)
    }
}

private struct LevelTile: View {
    @Environment(\.theme) private var theme
    let level: Level
    let record: LevelRecord

    var body: some View {
        let fill = record.solved ? theme.accent.color : theme.card
        let text = record.solved ? theme.accentInk.color : theme.ink.color
        ZStack {
            if level.geometry == .hex {
                HexagonShape().fill(fill)
                HexagonShape().stroke(theme.ink.color.opacity(theme.outlineOpacity), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            } else {
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(fill).padding(3)
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(theme.ink.color.opacity(theme.outlineOpacity), lineWidth: 1.5).padding(3)
            }
            Text("\(level.id)")
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(text)
            if record.inProgress {
                Circle().fill(theme.ink.color).frame(width: 5, height: 5).offset(y: 15)
            }
        }
        .frame(height: 56)
        .contentShape(Rectangle())
        .accessibilityLabel("Puzzle \(level.id), \(level.difficulty.rawValue)\(record.solved ? ", solved" : "")")
    }
}
