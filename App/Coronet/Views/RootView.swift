import SwiftUI

struct RootView: View {
    @Environment(\.theme) private var theme
    @State private var path: [Route] = RootView.initialPath
    @State private var showSettings = false

    var body: some View {
        NavigationStack(path: $path) {
            PacksView(path: $path)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .pack(let id):
                        PackDetailView(packID: id, path: $path)
                    case .level(let pack, let index):
                        GameView(packID: pack, index: index, path: $path)
                            .id(route)
                    }
                }
        }
        // Settings belong to the window, not to one screen, so they can be opened from
        // anywhere, including the middle of a puzzle.
        .environment(\.settingsShown, $showSettings)
        .sheet(isPresented: $showSettings) { SettingsView() }
        #if os(macOS)
        .focusedSceneValue(\.settingsShown, $showSettings)
        #endif
    }

    /// In debug builds, `-debugRoute first-steps:12` opens straight on a level.
    private static var initialPath: [Route] {
        #if DEBUG
        if let text = UserDefaults.standard.string(forKey: "debugRoute") {
            let parts = text.split(separator: ":")
            if parts.count == 2, let index = Int(parts[1]) {
                return [.pack(String(parts[0])), .level(pack: String(parts[0]), index: index - 1)]
            }
            return [.pack(text)]
        }
        #endif
        return []
    }
}

extension EnvironmentValues {
    /// Whether the settings sheet of this window is open. Set it to open the settings.
    @Entry var settingsShown: Binding<Bool> = .constant(false)
}

extension FocusedValues {
    /// The same switch for the window in front, for the Settings menu command on the Mac.
    @Entry var settingsShown: Binding<Bool>?
}

/// The gear in the toolbar of every screen.
struct SettingsButton: View {
    @Environment(\.settingsShown) private var settingsShown

    var body: some View {
        Button("Settings", systemImage: "gearshape") { settingsShown.wrappedValue = true }
    }
}

/// The theme's background, filling the screen behind a page.
struct ThemedPage<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            content
        }
        .foregroundStyle(theme.ink.color)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
    }
}
