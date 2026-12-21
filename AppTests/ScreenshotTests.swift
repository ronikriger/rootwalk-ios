import RootwalkCore
import StoreKitTest
import SwiftUI
import XCTest
@testable import Rootwalk

/// Renders the main screens to PNG files when SHOTS_DIR is set. CI uses this
/// for the App Store screenshots; without SHOTS_DIR the test is skipped.
@MainActor
final class ScreenshotTests: XCTestCase {
    private var url: URL!
    private var folder: URL!
    private let day = DayKey(year: 2026, month: 12, day: 24)

    override func setUp() async throws {
        guard let path = ProcessInfo.processInfo.environment["SHOTS_DIR"], !path.isEmpty else {
            throw XCTSkip("SHOTS_DIR isn't set")
        }
        folder = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = FileManager.default.temporaryDirectory.appendingPathComponent("rootwalk-shots-\(UUID().uuidString).json")
        UserDefaults.standard.set(true, forKey: "onboarded")
    }

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: "onboarded")
        if let url { try? FileManager.default.removeItem(at: url) }
    }

    private func makeStore(day: DayKey? = nil, brain: ScriptedBrain? = nil) -> GameStore {
        let day = day ?? self.day
        // Four cracked vaults before today, for a streak and a story so far.
        for back in stride(from: -4, through: -1, by: 1) {
            let earlier = day.adding(days: back)
            let store = GameStore(fileURL: url, brain: ScriptedBrain(), clock: { earlier })
            store.syncHealthSteps(5200)
            playTwoGuesses(store)
            type(store, store.code)
            store.runGuess()
        }
        return GameStore(fileURL: url, brain: brain ?? ScriptedBrain(), clock: { day })
    }

    private func type(_ store: GameStore, _ digits: [Int]) {
        for d in digits { store.tapDigit(d) }
    }

    /// Two sensible wrong guesses, built from the day's own code.
    private func playTwoGuesses(_ store: GameStore) {
        let c = store.code
        let out = (0...9).filter { !c.contains($0) }
        type(store, [c[1], out[0], out[1], c[3]]); store.runGuess()
        type(store, [c[0], c[1], out[2], out[3]]); store.runGuess()
    }

    private func shoot<V: View>(_ name: String, _ view: V, store: GameStore, plus: PlusStore? = nil, height: CGFloat? = nil) async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        var size = scene.screen.bounds.size
        if let height { size.height = height }
        window.frame = CGRect(origin: .zero, size: size)
        window.overrideUserInterfaceStyle = .dark
        window.rootViewController = UIHostingController(rootView: view
            .environment(store)
            .environment(HealthSteps(preview: .ready))
            .environment(GameCenter())
            .environment(Reminders())
            .environment(plus ?? PlusStore())
            .preferredColorScheme(.dark))
        window.isHidden = false
        window.layoutIfNeeded()
        try await Task.sleep(for: .seconds(1.5))
        let format = UIGraphicsImageRendererFormat()
        format.scale = scene.screen.scale
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        try XCTUnwrap(image.pngData()).write(to: folder.appendingPathComponent("\(name).png"))
    }

    func testMainScreens() async throws {
        let store = makeStore()
        store.syncHealthSteps(6240)
        playTwoGuesses(store)
        for d in (0...9).filter({ !store.code.contains($0) }).prefix(3) { store.cycleNote(d) }
        try await shoot("1-today", ContentView(), store: store)
        try await shoot("full-today", ContentView(), store: store, height: 2300)

        type(store, store.code)
        store.runGuess()
        try await shoot("2-cracked", ScrollView { BreachView().padding(16) }.background(Theme.bg), store: store)
        try await shoot("full-cracked", ContentView(), store: store, height: 2300)
        try await shoot("4-story", NavigationStack { StoryList() }, store: store)
        try await shoot("achievements", NavigationStack { AchievementsList() }, store: store)
        try await shoot("settings", SettingsView(), store: store)
        store.setMode(.archive)
        try await shoot("archive-locked", ScrollView { BreachView().padding(16) }.background(Theme.bg), store: store)
        store.hasPlus = true
        try await shoot("archive", ScrollView { BreachView().padding(16) }.background(Theme.bg), store: store)
        for page in 0...2 {
            try await shoot("onboarding-\(page + 1)", OnboardingView(startPage: page) {}, store: store)
        }
    }

    /// The paywall with a price, for the subscription's review screenshot.
    func testPaywall() async throws {
        let session = try SKTestSession(configurationFileNamed: "Rootwalk")
        session.resetToDefaultState()
        session.clearTransactions()
        let plus = PlusStore()
        await plus.load()
        XCTAssertNotNil(plus.product)
        try await shoot("plus", PaywallView(), store: makeStore(), plus: plus)
    }

    func testGuardScreen() async throws {
        let brain = ScriptedBrain()
        brain.turns = [
            GuardTurn(reply: "Hm. You're the first one tonight to ask how I'm doing. Slow, since you ask.", trustChange: 2),
            GuardTurn(reply: "Twelve good years. You'd have liked each other. So what brings you here at this hour?", trustChange: 3),
        ]
        // Mott is on duty that night.
        let store = makeStore(day: DayKey(year: 2026, month: 12, day: 3), brain: brain)
        store.syncHealthSteps(6240)
        store.startGuardMission()
        XCTAssertEqual(store.guardMission?.persona.name, "Mott")
        _ = await store.sendToGuard("Evening. Long shift? You look like you could use a coffee.")
        _ = await store.sendToGuard("Someone told me about your old dog. What was it like?")
        try await shoot("3-guard", GuardChatView(), store: store)
    }
}
