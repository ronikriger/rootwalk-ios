import Foundation

/// Every tunable number in the game, in one place.
public enum Rules {
    /// Free bandwidth every day, in MB, before any walking.
    public static let starterMB = 10
    /// Steps it takes to earn 1 MB.
    public static let stepsPerMB = 100
    /// The first guess costs this; each later guess costs 1 MB more.
    public static let firstGuessMB = 4
    public static let sniffMB = 8
    public static let probeMB = 20
    public static let maxGuesses = 8
    public static let codeLength = 4
    /// Steps at which the roots in the scene are fully grown.
    public static let rootGoalSteps = 6000

    // Guard missions
    public static let guardStartTrust = 3
    public static let guardWinTrust = 10
    public static let guardMaxTurns = 6
    /// Each message to a guard costs this much bandwidth.
    public static let guardMessageMB = 3
    /// Guard missions a day without Rootwalk Plus.
    public static let freeGuardMissionsPerDay = 1
}

/// Feedback for one guess: right digit in the right slot (locked),
/// right digit in the wrong slot (loose).
public struct Feedback: Equatable, Codable, Sendable {
    public let locked: Int
    public let loose: Int

    public init(locked: Int, loose: Int) {
        self.locked = locked
        self.loose = loose
    }

    public var isSolved: Bool { locked == Rules.codeLength }
    public var misses: Int { Rules.codeLength - locked - loose }
}

public func score(code: [Int], guess: [Int]) -> Feedback {
    let locked = zip(code, guess).filter { $0 == $1 }.count
    let shared = guess.filter { code.contains($0) }.count
    return Feedback(locked: locked, loose: shared - locked)
}

/// A guess is valid when it has four different digits from 0 to 9.
public func isValidGuess(_ guess: [Int]) -> Bool {
    guess.count == Rules.codeLength
        && Set(guess).count == Rules.codeLength
        && guess.allSatisfy { (0...9).contains($0) }
}

/// All 5,040 possible codes.
public let allCodes: [[Int]] = {
    var out: [[Int]] = []
    func build(_ prefix: [Int]) {
        if prefix.count == Rules.codeLength { out.append(prefix); return }
        for d in 0...9 where !prefix.contains(d) { build(prefix + [d]) }
    }
    build([])
    return out
}()

/// How many codes still fit every guess so far.
public func candidatesLeft(code: [Int], guesses: [[Int]]) -> Int {
    let fb = guesses.map { score(code: code, guess: $0) }
    return allCodes.filter { cand in
        zip(guesses, fb).allSatisfy { score(code: cand, guess: $0) == $1 }
    }.count
}

public enum Rank: String, Sendable {
    case ghost = "Ghost entry"
    case clean = "Clean entry"
    case noisy = "Noisy entry"
    case close = "Close call"
    case traced = "Traced"

    public init(status: VaultStatus, guesses: Int) {
        switch (status, guesses) {
        case (.lost, _): self = .traced
        case (_, ...3): self = .ghost
        case (_, ...5): self = .clean
        case (_, ...7): self = .noisy
        default: self = .close
        }
    }
}
