import Foundation

/// Game Center achievements. The raw value is the achievement ID to create
/// in App Store Connect.
public enum Achievement: String, CaseIterable, Sendable {
    case firstCrack = "rootwalk.first_crack"
    case ghostEntry = "rootwalk.ghost_entry"
    case cleanHands = "rootwalk.clean_hands"
    case streak3 = "rootwalk.streak_3"
    case streak7 = "rootwalk.streak_7"
    case steps10k = "rootwalk.steps_10k"
    case smoothTalker = "rootwalk.smooth_talker"
    case seasonOne = "rootwalk.season_1"

    public var title: String {
        switch self {
        case .firstCrack: "First breach"
        case .ghostEntry: "Ghost"
        case .cleanHands: "Clean hands"
        case .streak3: "Three nights running"
        case .streak7: "Week on the mesh"
        case .steps10k: "Long way round"
        case .smoothTalker: "Smooth talker"
        case .seasonOne: "Under the river"
        }
    }

    public var detail: String {
        switch self {
        case .firstCrack: "Crack your first daily vault."
        case .ghostEntry: "Crack a daily vault in three guesses or fewer."
        case .cleanHands: "Crack a daily vault without sniff or probe."
        case .streak3: "Crack the daily vault three days in a row."
        case .streak7: "Crack the daily vault seven days in a row."
        case .steps10k: "Walk 10,000 steps in one day."
        case .smoothTalker: "Talk your way past a guard."
        case .seasonOne: "Crack 28 vaults and read all of Season 1."
        }
    }
}

/// Game Center leaderboards. The raw value is the leaderboard ID.
public enum Leaderboard: String, CaseIterable, Sendable {
    /// Classic, high score: total daily vaults cracked.
    case vaultsCracked = "rootwalk.vaults_cracked"
    /// Classic, high score: longest streak.
    case bestStreak = "rootwalk.best_streak"
    /// Recurring daily, high score: today's steps.
    case dailySteps = "rootwalk.daily_steps"
}

extension Achievement {
    /// Comes from Apple Health data, so it's only sent to Game Center if the
    /// player chose to share steps.
    public var usesHealthData: Bool { self == .steps10k }
}

extension Profile {
    /// The longest run of consecutive cracked days ever.
    public func longestStreak() -> Int {
        let won = Set(days.filter { $0.value.vault.status == .won }.keys)
        var best = 0
        for day in won where !won.contains(day.adding(days: -1)) {
            var n = 1
            var next = day.adding(days: 1)
            while won.contains(next) {
                n += 1
                next = next.adding(days: 1)
            }
            best = max(best, n)
        }
        return best
    }

    public var totalCracked: Int { days.values.filter { $0.vault.status == .won }.count }

    /// Every achievement the player has earned so far.
    public func earnedAchievements() -> Set<Achievement> {
        var out = Set<Achievement>()
        let wins = days.values.filter { $0.vault.status == .won }
        if !wins.isEmpty { out.insert(.firstCrack) }
        if wins.contains(where: { $0.vault.guesses.count <= 3 }) { out.insert(.ghostEntry) }
        if wins.contains(where: { $0.vault.sniffed.isEmpty && $0.vault.probed.isEmpty && !$0.vault.guardProbe }) { out.insert(.cleanHands) }
        let longest = longestStreak()
        if longest >= 3 { out.insert(.streak3) }
        if longest >= 7 { out.insert(.streak7) }
        if days.values.contains(where: { $0.steps >= 10_000 }) { out.insert(.steps10k) }
        if guardWins > 0 { out.insert(.smoothTalker) }
        if wins.count >= story.count { out.insert(.seasonOne) }
        return out
    }
}
