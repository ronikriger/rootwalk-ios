import Foundation

public enum VaultStatus: String, Codable, Sendable {
    case open, won, lost
}

public enum NoteMark: String, Codable, Sendable {
    case out
    case inCode = "in"

    /// Tapping a note cycles: unknown, out, in, unknown.
    public static func next(after mark: NoteMark?) -> NoteMark? {
        switch mark {
        case nil: return .out
        case .out: return .inCode
        case .inCode: return nil
        }
    }
}

public enum GameError: Error, Equatable {
    /// Not enough bandwidth: `mb` needed in all, about `steps` more to walk.
    case needBandwidth(mb: Int, steps: Int)
    case invalidGuess
    case closed
    case nothingLeft
}

/// One vault's play: the guesses, tools used, notes and outcome.
public struct VaultState: Codable, Equatable, Sendable {
    public var guesses: [[Int]] = []
    public var sniffed: [Int] = []
    /// Slot index to the digit a probe revealed.
    public var probed: [Int: Int] = [:]
    public var notes: [Int: NoteMark] = [:]
    public var status: VaultStatus = .open
    /// True when a guard gave away a slot for free.
    public var guardProbe = false

    public init() {}

    private enum CodingKeys: String, CodingKey { case guesses, sniffed, probed, notes, status, guardProbe }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guesses = try c.decodeIfPresent([[Int]].self, forKey: .guesses) ?? []
        sniffed = try c.decodeIfPresent([Int].self, forKey: .sniffed) ?? []
        probed = try c.decodeIfPresent([Int: Int].self, forKey: .probed) ?? [:]
        notes = try c.decodeIfPresent([Int: NoteMark].self, forKey: .notes) ?? [:]
        status = try c.decodeIfPresent(VaultStatus.self, forKey: .status) ?? .open
        guardProbe = try c.decodeIfPresent(Bool.self, forKey: .guardProbe) ?? false
    }

    public var nextGuessCost: Int { Rules.firstGuessMB + guesses.count }
    public var triesLeft: Int { Rules.maxGuesses - guesses.count }

    public func rank() -> Rank { Rank(status: status, guesses: guesses.count) }

    /// Index of the first earlier guess this one contradicts, or nil if it
    /// could still be the code.
    public func contradiction(for guess: [Int], code: [Int]) -> Int? {
        guesses.firstIndex { score(code: code, guess: $0) != score(code: guess, guess: $0) }
    }

    public func isMarkedOut(_ digit: Int) -> Bool {
        sniffed.contains(digit) || notes[digit] == .out
    }

    public mutating func cycleNote(_ digit: Int) {
        guard !sniffed.contains(digit) else { return }
        notes[digit] = NoteMark.next(after: notes[digit])
    }

    // These apply a move without any cost. DayRecord charges bandwidth first;
    // training and archive vaults use them directly.

    public mutating func applyGuess(_ guess: [Int], code: [Int]) throws -> Feedback {
        guard status == .open else { throw GameError.closed }
        guard isValidGuess(guess) else { throw GameError.invalidGuess }
        guesses.append(guess)
        let fb = score(code: code, guess: guess)
        if fb.isSolved { status = .won } else if guesses.count >= Rules.maxGuesses { status = .lost }
        return fb
    }

    func sniffPool(code: [Int]) -> [Int] {
        (0...9).filter { !code.contains($0) && !sniffed.contains($0) }
    }

    public mutating func applySniff<R: UnitRandom>(code: [Int], rng: inout R) throws -> Int {
        guard status == .open else { throw GameError.closed }
        let pool = sniffPool(code: code)
        guard !pool.isEmpty else { throw GameError.nothingLeft }
        let digit = pool[min(pool.count - 1, Int(rng.nextUnit() * Double(pool.count)))]
        sniffed.append(digit)
        notes[digit] = nil
        return digit
    }

    public mutating func applyProbe(slot: Int, code: [Int]) throws -> Int {
        guard status == .open else { throw GameError.closed }
        guard (0..<Rules.codeLength).contains(slot), probed[slot] == nil else { throw GameError.nothingLeft }
        probed[slot] = code[slot]
        return code[slot]
    }
}

/// One day: steps walked, bandwidth spent and that day's vault.
public struct DayRecord: Codable, Equatable, Sendable {
    public var steps: Int = 0
    public var spent: Int = 0
    public var vault = VaultState()

    public init() {}

    private enum CodingKeys: String, CodingKey { case steps, spent, vault }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        steps = try c.decodeIfPresent(Int.self, forKey: .steps) ?? 0
        spent = try c.decodeIfPresent(Int.self, forKey: .spent) ?? 0
        vault = try c.decodeIfPresent(VaultState.self, forKey: .vault) ?? VaultState()
    }

    public var bandwidth: Int { Rules.starterMB + steps / Rules.stepsPerMB - spent }

    /// Pays for one message to a guard.
    public mutating func chargeGuardMessage() throws {
        try charge(Rules.guardMessageMB)
    }

    /// A guard who lets you in reveals one unprobed slot of today's vault,
    /// for free. Returns the slot, or nil if the vault is closed or fully probed.
    public mutating func grantGuardProbe<R: UnitRandom>(code: [Int], rng: inout R) -> Int? {
        guard vault.status == .open else { return nil }
        let open = (0..<Rules.codeLength).filter { vault.probed[$0] == nil }
        guard !open.isEmpty else { return nil }
        let slot = open[min(open.count - 1, Int(rng.nextUnit() * Double(open.count)))]
        vault.probed[slot] = code[slot]
        vault.guardProbe = true
        return slot
    }

    /// Steps only go up within a day.
    public mutating func syncSteps(_ count: Int) {
        steps = max(steps, count)
    }

    private mutating func charge(_ mb: Int) throws {
        guard bandwidth >= mb else {
            throw GameError.needBandwidth(mb: mb, steps: (mb - bandwidth) * Rules.stepsPerMB)
        }
        spent += mb
    }

    public mutating func guess(_ guess: [Int], code: [Int]) throws -> Feedback {
        guard vault.status == .open else { throw GameError.closed }
        guard isValidGuess(guess) else { throw GameError.invalidGuess }
        try charge(vault.nextGuessCost)
        return try vault.applyGuess(guess, code: code)
    }

    public mutating func sniff<R: UnitRandom>(code: [Int], rng: inout R) throws -> Int {
        guard vault.status == .open else { throw GameError.closed }
        guard !vault.sniffPool(code: code).isEmpty else { throw GameError.nothingLeft }
        try charge(Rules.sniffMB)
        return try vault.applySniff(code: code, rng: &rng)
    }

    public func canProbe(slot: Int) -> Bool {
        vault.status == .open && (0..<Rules.codeLength).contains(slot) && vault.probed[slot] == nil
    }

    public mutating func probe(slot: Int, code: [Int]) throws -> Int {
        guard canProbe(slot: slot) else { throw GameError.nothingLeft }
        try charge(Rules.probeMB)
        return try vault.applyProbe(slot: slot, code: code)
    }
}

/// A free practice vault with a random code.
public struct TrainingRun: Codable, Equatable, Sendable {
    public let code: [Int]
    public var vault = VaultState()

    public init(code: [Int]) { self.code = code }

    public static func random() -> TrainingRun {
        var rng = SystemUnitRandom()
        return TrainingRun(code: makeCode(&rng))
    }

    public mutating func guess(_ guess: [Int]) throws -> Feedback {
        try vault.applyGuess(guess, code: code)
    }

    public mutating func sniff() throws -> Int {
        var rng = SystemUnitRandom()
        return try vault.applySniff(code: code, rng: &rng)
    }

    public mutating func probe(slot: Int) throws -> Int {
        try vault.applyProbe(slot: slot, code: code)
    }
}

/// Everything saved on the phone.
public struct Profile: Codable, Equatable, Sendable {
    public var days: [DayKey: DayRecord] = [:]
    /// Test control: play as if it were this many days later.
    public var dayOffset = 0
    /// Past daily vaults replayed from the archive (Rootwalk Plus).
    public var archive: [DayKey: VaultState] = [:]
    /// Guard missions by day.
    public var guardDays: [DayKey: GuardDay] = [:]
    /// Guards talked past, ever.
    public var guardWins = 0

    public init() {}

    public func record(for day: DayKey) -> DayRecord { days[day] ?? DayRecord() }

    /// Days in a row with a cracked vault, ending today (or yesterday, if
    /// today's vault is still open).
    public func streak(today: DayKey) -> Int {
        var day = today
        if days[day]?.vault.status != .won { day = day.adding(days: -1) }
        var n = 0
        while days[day]?.vault.status == .won {
            n += 1
            day = day.adding(days: -1)
        }
        return n
    }

    /// How many vaults the player has cracked up to and including `day`.
    public func vaultsCracked(through day: DayKey) -> Int {
        days.filter { $0.key <= day && $0.value.vault.status == .won }.count
    }

    // Stored with string keys so the file stays readable.
    private enum CodingKeys: String, CodingKey { case days, dayOffset, archive, guardDays, guardWins }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = Profile.byDay(try c.decodeIfPresent([String: DayRecord].self, forKey: .days))
        dayOffset = try c.decodeIfPresent(Int.self, forKey: .dayOffset) ?? 0
        archive = Profile.byDay(try c.decodeIfPresent([String: VaultState].self, forKey: .archive))
        guardDays = Profile.byDay(try c.decodeIfPresent([String: GuardDay].self, forKey: .guardDays))
        guardWins = try c.decodeIfPresent(Int.self, forKey: .guardWins) ?? 0
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Profile.byID(days), forKey: .days)
        try c.encode(dayOffset, forKey: .dayOffset)
        try c.encode(Profile.byID(archive), forKey: .archive)
        try c.encode(Profile.byID(guardDays), forKey: .guardDays)
        try c.encode(guardWins, forKey: .guardWins)
    }

    private static func byDay<V>(_ raw: [String: V]?) -> [DayKey: V] {
        Dictionary(uniqueKeysWithValues: (raw ?? [:]).compactMap { k, v in DayKey(k).map { ($0, v) } })
    }

    private static func byID<V>(_ map: [DayKey: V]) -> [String: V] {
        Dictionary(uniqueKeysWithValues: map.map { ($0.key.id, $0.value) })
    }

    // MARK: Archive

    /// Past daily vaults, newest first: from yesterday back to vault #1.
    public func archiveDays(before today: DayKey) -> [DayKey] {
        var out: [DayKey] = []
        var day = today.adding(days: -1)
        while day >= DayKey.epoch {
            out.append(day)
            day = day.adding(days: -1)
        }
        return out
    }

    // MARK: Guard missions

    public func guardDay(for day: DayKey) -> GuardDay { guardDays[day] ?? GuardDay() }

    public func canStartGuardMission(on day: DayKey, plus: Bool) -> Bool {
        plus || guardDay(for: day).started < Rules.freeGuardMissionsPerDay
    }

    /// Records one exchange with today's guard. Returns the mission's status
    /// afterwards, or nil if there is no open mission.
    @discardableResult
    public mutating func recordGuardTurn(on day: DayKey, message: String, reply: String, trustChange: Int) -> VaultStatus? {
        var g = guardDay(for: day)
        guard var mission = g.current, mission.status == .open else { return nil }
        mission.record(message: message, reply: reply, trustChange: trustChange)
        if mission.status == .won { guardWins += 1 }
        g.current = mission
        guardDays[day] = g
        return mission.status
    }

    /// Starts a new mission with the next guard of the day.
    @discardableResult
    public mutating func startGuardMission(on day: DayKey) -> GuardMission {
        var g = guardDay(for: day)
        let mission = GuardMission(personaIndex: guardPersonaIndex(for: day, attempt: g.started))
        g.started += 1
        g.current = mission
        guardDays[day] = g
        return mission
    }
}
