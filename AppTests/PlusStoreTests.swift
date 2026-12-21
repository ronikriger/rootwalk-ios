import StoreKitTest
import XCTest
@testable import Rootwalk

/// Buys Rootwalk Plus against Rootwalk.storekit, Apple's local stand-in for
/// the App Store. No account or real money is involved.
@MainActor
final class PlusStoreTests: XCTestCase {
    private var session: SKTestSession!

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "Rootwalk")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
    }

    override func tearDown() async throws {
        session?.clearTransactions()
    }

    func testBuyingUnlocksPlus() async throws {
        let plus = PlusStore()
        await plus.load()
        XCTAssertEqual(plus.product?.id, PlusStore.productID)
        XCTAssertFalse(plus.isPlus)

        await plus.buy()
        XCTAssertTrue(plus.isPlus, plus.message ?? "no message")

        let reopened = PlusStore()
        await reopened.load()
        XCTAssertTrue(reopened.isPlus, "Plus survives a relaunch")
    }

    func testExpiredSubscriptionLocksAgain() async throws {
        let plus = PlusStore()
        await plus.load()
        await plus.buy()
        XCTAssertTrue(plus.isPlus, plus.message ?? "no message")
        try session.expireSubscription(productIdentifier: PlusStore.productID)
        // StoreKit needs a moment to notice.
        for _ in 0..<20 where plus.isPlus {
            try await Task.sleep(for: .milliseconds(250))
            await plus.refreshEntitlement()
        }
        XCTAssertFalse(plus.isPlus)
    }
}
