import GameKit
import SwiftUI

/// Game Center sign-in, the puzzles-solved leaderboard and one achievement per pack.
///
/// The identifiers below must match the ones created in App Store Connect.
@MainActor @Observable
final class GameCenterManager {
    static let solvedLeaderboard = "coronet.solved"

    /// App Store Connect allows only letters, digits, periods and underscores in an
    /// identifier, so the hyphens of a pack's own identifier become underscores.
    static func achievement(forPack id: String) -> String {
        "coronet.pack.\(id.replacingOccurrences(of: "-", with: "_"))"
    }

    /// True when the player is signed in and Game Center knows this game. The trophy button
    /// and all score reporting depend on it.
    private(set) var isSignedIn = false
    /// Game Center signs the player in even for a game it has no record of, then fails every
    /// request. That happens until the app is set up for Game Center in App Store Connect.
    private var gameUnrecognized = false

    func signIn() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            if let viewController {
                Self.present(viewController)
                return
            }
            guard let self else { return }
            if let error = error as? GKError, error.code == .gameUnrecognized {
                self.gameUnrecognized = true
            }
            self.isSignedIn = GKLocalPlayer.local.isAuthenticated && !self.gameUnrecognized
        }
    }

    func showDashboard() {
        guard isSignedIn else { return }
        GKAccessPoint.shared.trigger(handler: {})
    }

    func reportSolved(total: Int) {
        guard isSignedIn else { return }
        Task {
            try? await GKLeaderboard.submitScore(
                total, context: 0, player: GKLocalPlayer.local,
                leaderboardIDs: [Self.solvedLeaderboard])
        }
    }

    func reportPack(id: String, solved: Int, of total: Int) {
        guard isSignedIn, total > 0 else { return }
        let achievement = GKAchievement(identifier: Self.achievement(forPack: id))
        achievement.percentComplete = Double(solved) / Double(total) * 100
        achievement.showsCompletionBanner = true
        Task {
            try? await GKAchievement.report([achievement])
        }
    }

    #if os(macOS)
    private static func present(_ viewController: NSViewController) {
        NSApp.keyWindow?.contentViewController?.presentAsSheet(viewController)
    }
    #else
    private static func present(_ viewController: UIViewController) {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        scene?.keyWindow?.rootViewController?.present(viewController, animated: true)
    }
    #endif
}
