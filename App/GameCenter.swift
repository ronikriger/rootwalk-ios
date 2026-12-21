import Foundation
import GameKit
import Observation
import RootwalkCore
import UIKit

/// Signs in to Game Center and reports leaderboard scores and achievements.
/// Everything is optional: the game works the same without Game Center.
@MainActor
@Observable
final class GameCenter {
    private(set) var isSignedIn = false
    private(set) var playerName: String?
    private(set) var signInFailed = false
    /// Steps come from Apple Health, so they stay on the phone unless the
    /// player turns this on.
    private(set) var sharesSteps = UserDefaults.standard.bool(forKey: "gc.sharesSteps")

    @ObservationIgnored private var pending: Profile?
    @ObservationIgnored private var reportTask: Task<Void, Never>?
    @ObservationIgnored private let defaults = UserDefaults.standard

    private var reported: Set<String> {
        get { Set(defaults.stringArray(forKey: "gc.reportedAchievements") ?? []) }
        set { defaults.set(Array(newValue), forKey: "gc.reportedAchievements") }
    }

    private var lastScores: [String: Int] {
        get { defaults.dictionary(forKey: "gc.lastScores") as? [String: Int] ?? [:] }
        set { defaults.set(newValue, forKey: "gc.lastScores") }
    }

    func setSharesSteps(_ on: Bool, profile: Profile) {
        sharesSteps = on
        defaults.set(on, forKey: "gc.sharesSteps")
        scheduleReport(profile: profile)
    }

    func signIn() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, _ in
            Task { @MainActor in
                if let viewController {
                    GameCenter.present(viewController)
                    return
                }
                guard let self else { return }
                let player = GKLocalPlayer.local
                self.isSignedIn = player.isAuthenticated
                self.signInFailed = !player.isAuthenticated
                self.playerName = player.isAuthenticated ? player.displayName : nil
                GKAccessPoint.shared.isActive = false
                if let pending = self.pending { self.scheduleReport(profile: pending) }
            }
        }
    }

    /// Reports a couple of seconds after the last change, so a burst of
    /// taps sends one update.
    func scheduleReport(profile: Profile) {
        pending = profile
        guard isSignedIn else { return }
        reportTask?.cancel()
        reportTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await self?.report(profile: profile)
        }
    }

    private func report(profile: Profile) async {
        let today = DayKey.today()
        var scores: [(Leaderboard, String, Int)] = [
            (.vaultsCracked, Leaderboard.vaultsCracked.rawValue, profile.totalCracked),
            (.bestStreak, Leaderboard.bestStreak.rawValue, profile.longestStreak()),
        ]
        if sharesSteps {
            // The daily board resets each day, so it's tracked per day.
            scores.append((.dailySteps, "\(Leaderboard.dailySteps.rawValue).\(today.id)", profile.record(for: today).steps))
        }
        var sent = lastScores
        for (board, key, value) in scores where value > 0 && sent[key] != value {
            do {
                try await GKLeaderboard.submitScore(value, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board.rawValue])
                sent[key] = value
            } catch {
                print("Game Center score not sent: \(error.localizedDescription)")
            }
        }
        lastScores = sent.filter { !$0.key.hasPrefix(Leaderboard.dailySteps.rawValue) || $0.key.hasSuffix(today.id) }

        let fresh = profile.earnedAchievements()
            .filter { sharesSteps || !$0.usesHealthData }
            .map(\.rawValue).filter { !reported.contains($0) }
        guard !fresh.isEmpty else { return }
        let achievements = fresh.map { id -> GKAchievement in
            let a = GKAchievement(identifier: id)
            a.percentComplete = 100
            a.showsCompletionBanner = true
            return a
        }
        do {
            try await GKAchievement.report(achievements)
            reported.formUnion(fresh)
        } catch {
            print("Game Center achievements not sent: \(error.localizedDescription)")
        }
    }

    func showLeaderboards() {
        GKAccessPoint.shared.trigger(state: .leaderboards) {}
    }

    func showAchievements() {
        GKAccessPoint.shared.trigger(state: .achievements) {}
    }

    private static func present(_ viewController: UIViewController) {
        let root = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
        var top = root
        while let next = top?.presentedViewController { top = next }
        top?.present(viewController, animated: true)
    }
}
