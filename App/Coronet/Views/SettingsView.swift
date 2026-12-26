import SwiftUI
import StoreKit
import PuzzleCore

struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(PurchaseManager.self) private var purchases
    @Environment(Library.self) private var library
    @AppStorage("themeID") private var themeID = Theme.paper.id
    @State private var sample: ThemeSample?
    @AppStorage("autoCross") private var autoCross = true
    @AppStorage("showMistakes") private var showMistakes = false
    @AppStorage("showTimer") private var showTimer = true

    var body: some View {
        ThemedPage {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text("Settings").font(.title.weight(.bold))
                        Spacer()
                        Button("Done") { dismiss() }
                            .font(.headline)
                            .buttonStyle(.plain)
                    }

                    Text("Theme").font(.headline)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 12) {
                        ForEach(Theme.all) { option in
                            Button {
                                withAnimation(.easeInOut(duration: 0.25)) { themeID = option.id }
                            } label: {
                                ThemeTile(option: option, selected: option.id == themeID, sample: sample)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(option.name). \(option.blurb)")
                            .accessibilityAddTraits(option.id == themeID ? .isSelected : [])
                        }
                    }
                    Text(Theme.named(themeID).blurb)
                        .font(.footnote)
                        .opacity(0.7)
                        .frame(maxWidth: .infinity, alignment: .center)

                    Text("Play").font(.headline).padding(.top, 4)
                    // Each row takes the full width. On the Mac a toggle is a checkbox only as wide
                    // as its label, and the stack would center the short ones.
                    VStack(spacing: 0) {
                        Toggle(isOn: $autoCross) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Auto-cross")
                                Text("Placing a queen marks the cells it rules out. Removing it clears them again.")
                                    .font(.caption)
                                    .opacity(0.7)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        Divider().overlay(theme.ink.color.opacity(0.2))
                        Toggle(isOn: $showMistakes) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Show wrong queens")
                                Text("A queen in the wrong cell turns red as soon as you place it.")
                                    .font(.caption)
                                    .opacity(0.7)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        Divider().overlay(theme.ink.color.opacity(0.2))
                        Toggle("Show the timer", isOn: $showTimer)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                    .tint(theme.style == .paper ? RGB(0x6E8B5B).color : theme.accent.color)
                    .themedCard()

                    Button("Restore purchase") {
                        Task { await purchases.restore() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                    if let message = purchases.message {
                        Text(message).font(.footnote).opacity(0.7)
                    }
                }
                .padding(22)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            if sample == nil { sample = ThemeSample(library: library) }
        }
        .environment(\.theme, Theme.named(themeID))
        .fontDesign(Theme.named(themeID).fontDesign)
        .preferredColorScheme(Theme.named(themeID).scheme)
        #if os(macOS)
        .frame(width: 440, height: 720)
        #endif
    }
}

/// A corner of a real puzzle, used to show each theme as it looks on the board.
struct ThemeSample {
    let puzzle: Puzzle
    let geometry: BoardGeometry
    let queen: Int?
    let cross: Int?

    @MainActor init?(library: Library) {
        let squares = library.shelves.first?.pack.levels.filter { $0.geometry == .square } ?? []
        guard let level = squares.min(by: { $0.size < $1.size }), let puzzle = level.puzzle else { return nil }
        self.puzzle = puzzle
        geometry = BoardGeometry(puzzle: puzzle)
        queen = geometry.cell(at: CGPoint(x: 1.5, y: 0.5))
        cross = geometry.cell(at: CGPoint(x: 2.5, y: 1.5))
    }
}

/// One theme in the picker: a piece of board drawn in that theme, and its name.
private struct ThemeTile: View {
    @Environment(\.theme) private var current
    let option: Theme
    let selected: Bool
    let sample: ThemeSample?

    var body: some View {
        let corner = RoundedRectangle(cornerRadius: current.style == .pixel ? 0 : 7, style: .continuous)
        VStack(spacing: 6) {
            ThemeSwatch(option: option, sample: sample)
                .frame(height: 62)
                .clipShape(corner)
                .overlay(corner.strokeBorder(current.ink.color.opacity(0.3)))
                .overlay(alignment: .topTrailing) {
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(.white, .black.opacity(0.75))
                            .padding(4)
                    }
                }
            Text(option.name)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(selected ? current.accentInk.color : current.ink.color)
        }
        .padding(7)
        .frame(maxWidth: .infinity)
        .themedCard(radius: 12, filled: selected ? current.accent.color : nil)
        .contentShape(Rectangle())
    }
}

/// The top left corner of a board in a theme, with a queen and a cross on it.
private struct ThemeSwatch: View {
    let option: Theme
    let sample: ThemeSample?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                option.background
                if let sample {
                    let scale = proxy.size.width / 3.3
                    let fit = BoardGeometry.Fit(scale: scale, origin: CGPoint(x: scale * 0.2, y: scale * 0.2))
                    BoardCanvas(puzzle: sample.puzzle, geometry: sample.geometry, fit: fit, theme: option)
                    mark(.queen, at: sample.queen, in: sample, fit)
                    mark(.cross, at: sample.cross, in: sample, fit)
                }
            }
            .environment(\.theme, option)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func mark(_ shown: Shown, at cell: Int?, in sample: ThemeSample, _ fit: BoardGeometry.Fit) -> some View {
        if let cell {
            MarkView(
                shown: shown, size: fit.scale * 0.62,
                backdrop: option.clearsUnderMarks ? option.cellFill(sample.puzzle.regions[cell]).color : nil)
                .position(fit.point(sample.geometry.centers[cell]))
        }
    }
}

/// The one-time purchase. It covers every paid pack on iPhone, iPad and Mac.
struct PaywallView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.purchase) private var purchase
    @Environment(Library.self) private var library
    @Environment(PurchaseManager.self) private var purchases
    @State private var isBuying = false

    var body: some View {
        let paid = library.shelves.filter { !$0.isFree }
        let puzzles = paid.reduce(0) { $0 + $1.pack.levels.count }
        ThemedPage {
            VStack(spacing: 18) {
                CrownShape().fill(theme.ink.color).frame(width: 54, height: 54)
                VStack(spacing: 4) {
                    Text("Unlock all packs").font(.title.weight(.bold))
                    Text("\(puzzles) more puzzles in \(paid.count) packs.\nOne purchase, yours on iPhone, iPad and Mac.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .opacity(0.75)
                }
                // The list scrolls when it has to, so the purchase button is always in view.
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(paid) { shelf in
                            HStack {
                                Text(shelf.entry.name).font(.headline)
                                Spacer()
                                Text("\(shelf.pack.levels.count) puzzles").font(.subheadline).opacity(0.7)
                            }
                        }
                    }
                    .padding(16)
                    .themedCard()
                    // Room for the card's outline and shadow, which the scroll view would clip.
                    .padding(6)
                }
                .scrollBounceBehavior(.basedOnSize)

                if let product = purchases.product {
                    Button(isBuying ? "Purchasing…" : "Unlock for \(product.displayPrice)") {
                        buy(product)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isBuying)
                } else {
                    Text(purchases.hasLoaded ? "The store is not available right now." : "Contacting the store…")
                        .font(.subheadline)
                        .opacity(0.7)
                }
                if let message = purchases.message {
                    Text(message).font(.footnote).opacity(0.7)
                }
                HStack(spacing: 28) {
                    Button("Restore purchase") { Task { await purchases.restore() } }
                    Button("Not now") { dismiss() }
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.plain)
            }
            .padding(24)
            .frame(maxWidth: 480)
        }
        .onChange(of: purchases.isUnlocked) { _, unlocked in
            if unlocked { dismiss() }
        }
        #if os(macOS)
        .frame(width: 440, height: 600)
        #endif
    }

    private func buy(_ product: Product) {
        isBuying = true
        Task {
            defer { isBuying = false }
            do {
                await purchases.finish(try await purchase(product))
            } catch {
                purchases.message = "The purchase did not go through."
            }
        }
    }
}
