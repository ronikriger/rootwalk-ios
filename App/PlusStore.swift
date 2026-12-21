import Foundation
import Observation
import StoreKit

/// Rootwalk Plus, a monthly subscription through the App Store.
/// It unlocks the archive of past vaults and unlimited guard missions.
@MainActor
@Observable
final class PlusStore {
    static let productID = "rootwalk.plus.monthly"

    private(set) var product: Product?
    private(set) var isPlus = false
    private(set) var busy = false
    private(set) var loading = false
    /// True once the App Store has answered, or failed to.
    private(set) var triedLoading = false
    var message: String?

    @ObservationIgnored private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case let .verified(transaction) = result { await transaction.finish() }
                await self?.refreshEntitlement()
            }
        }
    }

    func load() async {
        await refreshEntitlement()
        guard product == nil, !loading else { return }
        loading = true
        defer { loading = false; triedLoading = true }
        product = try? await Product.products(for: [PlusStore.productID]).first
    }

    func refreshEntitlement() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case let .verified(t) = result, t.productID == PlusStore.productID, t.revocationDate == nil {
                active = true
            }
        }
        isPlus = active
    }

    func buy() async {
        guard let product, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case let .success(verification):
                if case let .verified(transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlement()
                    message = "Welcome to Rootwalk Plus."
                } else {
                    message = "Apple couldn't verify that purchase."
                }
            case .pending:
                message = "Your purchase is waiting for approval."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "The purchase didn't go through: \(error.localizedDescription)"
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            message = isPlus ? "Rootwalk Plus restored." : "No active Rootwalk Plus on this Apple Account."
        } catch {
            message = "Couldn't restore: \(error.localizedDescription)"
        }
    }
}
