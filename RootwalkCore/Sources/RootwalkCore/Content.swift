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
