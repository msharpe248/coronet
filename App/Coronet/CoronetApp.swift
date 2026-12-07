import SwiftUI

@main
struct CoronetApp: App {
    @State private var library: Library
    @State private var progress: ProgressStore
    @State private var purchases: PurchaseManager
    @State private var gameCenter = GameCenterManager()
    @AppStorage("themeID") private var themeID = Theme.paper.id
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let library = Library()
        let progress = ProgressStore(persists: !AppInfo.isDemo)
        #if DEBUG
        if AppInfo.isDemo {
            progress.fillForDemo(library.shelves.map(\.pack))
        }
        #endif
        _library = State(initialValue: library)
        _progress = State(initialValue: progress)
        _purchases = State(initialValue: PurchaseManager(productID: library.unlockProductID))
    }

    var body: some Scene {
        // The name keeps the saved window position stable from one version to the next.
        WindowGroup(id: "main") {
            themed(RootView())
                .environment(progress)
                .environment(purchases)
                .environment(gameCenter)
                .onAppear {
                    if !AppInfo.isDemo { gameCenter.signIn() }
                    #if os(macOS) && DEBUG
                    AppInfo.applyDebugWindowSize()
                    #endif
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase != .active { progress.saveNow() }
                }
                #if os(macOS)
                .frame(minWidth: 400, minHeight: 640)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 470, height: 840)
        .commands {
            SettingsCommands()
            HelpCommands()
        }
        #endif

        #if os(macOS)
        Window("How to Play", id: RulesPresenter.windowID) {
            themed(RulesView())
                .frame(minWidth: 380, minHeight: 480)
        }
        .defaultSize(width: 460, height: 780)
        #endif
    }

    /// The pieces every window needs: the packs and the current look.
    private func themed(_ content: some View) -> some View {
        let theme = Theme.named(themeID)
        return content
            .environment(library)
            .environment(\.theme, theme)
            .fontDesign(theme.fontDesign)
            .tint(theme.ink.color)
            .preferredColorScheme(theme.scheme)
    }
}

#if os(macOS)
/// Settings in the app menu with the usual shortcut. It opens the settings of the window in front.
private struct SettingsCommands: Commands {
    @FocusedValue(\.settingsShown) private var settingsShown

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { settingsShown?.wrappedValue = true }
                .keyboardShortcut(",", modifiers: .command)
                .disabled(settingsShown == nil)
        }
    }
}

/// Puts the rules where Mac users look for them: the Help menu.
private struct HelpCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("How to Play") { openWindow(id: RulesPresenter.windowID) }
                .keyboardShortcut("?", modifiers: .command)
        }
    }
}
#endif

enum AppInfo {
    static var name: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? "Coronet"
    }

    /// `-demo YES` in a debug build starts with made-up progress and saves nothing, so
    /// screenshots can be taken without touching real progress, iCloud or Game Center.
    static var isDemo: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "demo")
        #else
        false
        #endif
    }

    #if os(macOS) && DEBUG
    /// `-debugWindow 1280x800` sets the size of the main window, for screenshots.
    /// `-debugWindow 1280x800+60+40` also sets where its bottom left corner goes.
    @MainActor static func applyDebugWindowSize() {
        let parts = (UserDefaults.standard.string(forKey: "debugWindow") ?? "")
            .split(whereSeparator: { "x+".contains($0) }).compactMap { Double($0) }
        guard parts.count >= 2 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            guard let window = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }) else { return }
            let origin = parts.count == 4 ? CGPoint(x: parts[2], y: parts[3]) : CGPoint(x: 80, y: 80)
            // Not remembered, so the next ordinary launch opens where the player left the window.
            window.setFrameAutosaveName("")
            window.setFrame(NSRect(origin: origin, size: CGSize(width: parts[0], height: parts[1])), display: true)
            // A window that is not in front is drawn greyed out, which spoils the picture.
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        }
    }
    #endif
}
