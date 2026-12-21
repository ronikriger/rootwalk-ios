import Foundation

/// Fictional companies. Each day's vault belongs to one of them.
public let targets = [
    "Vellum Logistics", "Halden Cold Storage", "Pike & Rook Insurance", "Marrow Transit",
    "Quillfeather Bank", "Gannet Parcel Co.", "Lumen Waterworks", "Sable Street Archive",
    "Corvid Data Farm", "Brightwater Ferries", "Odessa Row Hotel", "Kestrel Freight",
]

public func targetName(for day: DayKey) -> String {
    targets[Int(fnv1a(day.id) % UInt32(targets.count))]
}

public struct Intercept: Equatable, Sendable {
    public let from: String
    public let text: String
}

/// The story, one message per cracked vault.
public let story: [Intercept] = [
    Intercept(from: "OPS-7, night shift", text: "Someone is routing through the old pipe mesh on foot. Every node they pass wakes up. Find them."),
    Intercept(from: "Courier log", text: "Package for \"R.\" left under the bridge. Contents: a map of every buried line in the district."),
    Intercept(from: "OPS-7, morning", text: "The walker never stays connected. In, one file, out, gone before the trace closes."),
    Intercept(from: "Unsigned note", text: "The city grew its network like a tree. Roots under every street. Most people forgot they are there."),
    Intercept(from: "Finance desk", text: "The missing ledgers are not missing. Someone moved them into the archive nobody audits."),
    Intercept(from: "OPS-7, memo", text: "New rule: every terminal locks after eight tries. If the walker wants in, they will have to think, not guess."),
    Intercept(from: "To R.", text: "You are close. The last vault is under the river. Walk far enough and the roots will reach it."),
]

/// The message for the player's nth cracked vault (1-based).
public func intercept(forCracked n: Int) -> Intercept {
    story[(max(1, n) - 1) % story.count]
}

/// Codes still possible at the start and after each guess.
public func narrowing(code: [Int], guesses: [[Int]]) -> [Int] {
    (0...guesses.count).map { candidatesLeft(code: code, guesses: Array(guesses.prefix($0))) }
}

/// The text a player pastes into a group chat. It shows how the solve went,
/// never the code.
public func shareText(day: DayKey, record: DayRecord) -> String {
    let code = dailyCode(for: day)
    let v = record.vault
    let rows = v.guesses.map { g -> String in
        let f = score(code: code, guess: g)
        return String(repeating: "■", count: f.locked) + String(repeating: "□", count: f.loose) + String(repeating: "·", count: f.misses)
    }
    let tries = v.status == .won ? "\(v.guesses.count)" : "X"
    let chain = narrowing(code: code, guesses: v.guesses).map(formatCount).joined(separator: " → ")
    return ([
        "Rootwalk vault #\(day.vaultNumber) · \(tries)/\(Rules.maxGuesses) · \(v.rank().rawValue)",
        "\(formatCount(record.steps)) steps walked",
    ] + rows + ["Codes left: \(chain)"]).joined(separator: "\n")
}

public func formatCount(_ n: Int) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.locale = Locale(identifier: "en_US")
    return f.string(from: NSNumber(value: n)) ?? String(n)
}
