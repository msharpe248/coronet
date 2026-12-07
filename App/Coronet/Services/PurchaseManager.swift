import StoreKit
import SwiftUI

/// The one-time purchase that unlocks every paid pack.
///
/// The same product belongs to the iOS and macOS versions of the app, so buying it on one
/// platform unlocks the other for the same Apple Account.
@MainActor @Observable
final class PurchaseManager {
    let productID: String
    private(set) var product: Product?
    private(set) var isUnlocked = false
    /// True once the store has answered, whether or not the product was found.
    private(set) var hasLoaded = false
    var message: String?

    private var updates: Task<Void, Never>?

    init(productID: String) {
        self.productID = productID
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "debugUnlock") {
            isUnlocked = true
        }
        #endif
        // Purchases made on another device, or approved later, arrive here.
        updates = Task { [weak self] in
            for await update in StoreKit.Transaction.updates {
                await self?.accept(update)
            }
        }
        Task { await refresh() }
    }

    func refresh() async {
        if product == nil, !productID.isEmpty {
            product = try? await Product.products(for: [productID]).first
        }
        hasLoaded = true
        for await entitlement in StoreKit.Transaction.currentEntitlements {
            await accept(entitlement)
        }
    }

    /// Handles the outcome of a purchase started from a view.
    func finish(_ result: Product.PurchaseResult) async {
        switch result {
        case .success(let verification):
            await accept(verification)
        case .pending:
            message = "The purchase is waiting for approval."
        case .userCancelled:
            break
        @unknown default:
            break
        }
    }

    /// Asks the App Store to re-send past purchases. Shows a sign-in prompt, so only on request.
    func restore() async {
        do {
            try await AppStore.sync()
            await refresh()
            message = isUnlocked ? "Purchase restored." : "No earlier purchase was found."
        } catch {
            message = "Could not reach the App Store."
        }
    }

    private func accept(_ result: VerificationResult<StoreKit.Transaction>) async {
        guard case .verified(let transaction) = result, transaction.productID == productID else { return }
        isUnlocked = transaction.revocationDate == nil
        await transaction.finish()
    }
}
