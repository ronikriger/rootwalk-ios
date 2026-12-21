import XCTest
@testable import RootwalkCore

final class RootwalkCoreTests: XCTestCase {
    // Codes and targets computed by the web prototype, so both open the same vault.
    func testDailyCodeMatchesWebPrototype() {
        let expected: [(String, String, String)] = [
            ("2026-12-01", "2043", "Marrow Transit"),
            ("2026-12-21", "4270", "Halden Cold Storage"),
            ("2026-12-22", "5801", "Quillfeather Bank"),
            ("2027-01-01", "1206", "Vellum Logistics"),
            ("2027-03-15", "0213", "Sable Street Archive"),
        ]
        for (id, code, target) in expected {
            let day = DayKey(id)!
            XCTAssertEqual(dailyCode(for: day).map(String.init).joined(), code, id)
            XCTAssertEqual(targetName(for: day), target, id)
        }
    }

    func testVaultNumbers() {
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 1).vaultNumber, 1)
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 21).vaultNumber, 21)
        XCTAssertEqual(DayKey(year: 2027, month: 1, day: 1).vaultNumber, 32)
    }

    func testDayKeyArithmetic() {
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 31).adding(days: 1).id, "2027-01-01")
        XCTAssertEqual(DayKey(year: 2027, month: 3, day: 1).adding(days: -1).id, "2027-02-28")
    }

    func testScore() {
        XCTAssertEqual(score(code: [4, 2, 7, 0], guess: [1, 2, 3, 4]), Feedback(locked: 1, loose: 1))
        XCTAssertEqual(score(code: [4, 2, 7, 0], guess: [0, 4, 2, 7]), Feedback(locked: 0, loose: 4))
        XCTAssertTrue(score(code: [4, 2, 7, 0], guess: [4, 2, 7, 0]).isSolved)
    }

    func testValidGuess() {
        XCTAssertTrue(isValidGuess([0, 1, 2, 3]))
        XCTAssertFalse(isValidGuess([1, 1, 2, 3]))
        XCTAssertFalse(isValidGuess([1, 2, 3]))
    }

    // Matches the web prototype's results screen for vault #21.
    func testNarrowing() {
        XCTAssertEqual(allCodes.count, 5040)
        let counts = narrowing(code: [4, 2, 7, 0], guesses: [[1, 2, 3, 4], [5, 6, 7, 8], [9, 0, 1, 2], [4, 2, 7, 0]])
        XCTAssertEqual(counts, [5040, 720, 96, 44, 1])
    }

    func testGuessCostsRise() throws {
        var day = DayRecord()
        let code = [4, 2, 7, 0]
        XCTAssertEqual(day.bandwidth, 10)
        _ = try day.guess([1, 2, 3, 4], code: code) // 4 MB
        _ = try day.guess([5, 6, 7, 8], code: code) // 5 MB
        XCTAssertEqual(day.bandwidth, 1)
        XCTAssertThrowsError(try day.guess([9, 0, 1, 2], code: code)) {
            XCTAssertEqual($0 as? GameError, .needBandwidth(mb: 6, steps: 500))
        }
        XCTAssertEqual(day.vault.guesses.count, 2, "a refused guess is not recorded")
        day.syncSteps(1000)
        XCTAssertEqual(day.bandwidth, 11)
        let fb = try day.guess([4, 2, 7, 0], code: code)
        XCTAssertTrue(fb.isSolved)
        XCTAssertEqual(day.vault.status, .won)
        XCTAssertEqual(day.vault.rank(), .ghost)
        XCTAssertThrowsError(try day.guess([1, 2, 3, 4], code: code))
    }

    func testStepsOnlyGoUp() {
        var day = DayRecord()
        day.syncSteps(3000)
        day.syncSteps(1200)
        XCTAssertEqual(day.steps, 3000)
    }

    func testEightMissesLockTheVault() throws {
        var run = TrainingRun(code: [4, 2, 7, 0])
        for _ in 0..<8 { _ = try run.guess([1, 3, 5, 6]) }
        XCTAssertEqual(run.vault.status, .lost)
        XCTAssertEqual(run.vault.rank(), .traced)
    }

    func testSniffNeverHitsTheCode() throws {
        var day = DayRecord()
        day.syncSteps(10_000)
        var rng = SystemUnitRandom()
        let code = [4, 2, 7, 0]
        for _ in 0..<6 {
            let d = try day.sniff(code: code, rng: &rng)
            XCTAssertFalse(code.contains(d))
        }
        XCTAssertEqual(Set(day.vault.sniffed).count, 6)
        XCTAssertThrowsError(try day.sniff(code: code, rng: &rng)) { XCTAssertEqual($0 as? GameError, .nothingLeft) }
        XCTAssertEqual(day.spent, 48, "no charge when nothing is left to sniff")
    }

    func testProbe() throws {
        var day = DayRecord()
        XCTAssertThrowsError(try day.probe(slot: 2, code: [4, 2, 7, 0]))
        day.syncSteps(1000)
        XCTAssertEqual(try day.probe(slot: 2, code: [4, 2, 7, 0]), 7)
        XCTAssertFalse(day.canProbe(slot: 2))
    }

    func testNotesCycle() {
        var v = VaultState()
        v.cycleNote(3); XCTAssertEqual(v.notes[3], .out); XCTAssertTrue(v.isMarkedOut(3))
        v.cycleNote(3); XCTAssertEqual(v.notes[3], .inCode)
        v.cycleNote(3); XCTAssertNil(v.notes[3])
    }

    func testContradiction() throws {
        var run = TrainingRun(code: [4, 2, 7, 0])
        _ = try run.guess([1, 2, 3, 4])
        XCTAssertEqual(run.vault.contradiction(for: [0, 1, 2, 3], code: run.code), 0)
        XCTAssertNil(run.vault.contradiction(for: [4, 2, 7, 0], code: run.code))
    }

    func testStreak() {
        var p = Profile()
        let today = DayKey(year: 2026, month: 12, day: 21)
        func win(_ d: DayKey) { var r = DayRecord(); r.vault.status = .won; p.days[d] = r }
        win(today.adding(days: -1)); win(today.adding(days: -2))
        XCTAssertEqual(p.streak(today: today), 2, "open today keeps yesterday's streak")
        win(today)
        XCTAssertEqual(p.streak(today: today), 3)
        var lost = DayRecord(); lost.vault.status = .lost
        p.days[today.adding(days: -3)] = lost
        win(today.adding(days: -4))
        XCTAssertEqual(p.streak(today: today), 3)
        XCTAssertEqual(p.vaultsCracked(through: today), 4)
    }

    func testProfileRoundTrip() throws {
        var p = Profile()
        var r = DayRecord()
        r.syncSteps(4200)
        r.vault.notes[5] = .inCode
        r.vault.probed[1] = 2
        p.days[DayKey(year: 2026, month: 12, day: 21)] = r
        p.dayOffset = 2
        let data = try JSONEncoder().encode(p)
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("2026-12-21"))
        XCTAssertEqual(try JSONDecoder().decode(Profile.self, from: data), p)
    }

    func testShareText() throws {
        let day = DayKey(year: 2026, month: 12, day: 21)
        var r = DayRecord()
        r.syncSteps(4000)
        for g in [[1, 2, 3, 4], [5, 6, 7, 8], [9, 0, 1, 2], [4, 2, 7, 0]] { _ = try r.guess(g, code: dailyCode(for: day)) }
        XCTAssertEqual(shareText(day: day, record: r), """
        Rootwalk vault #21 · 4/8 · Clean entry
        4,000 steps walked
        ■□··
        ■···
        □□··
        ■■■■
        Codes left: 5,040 → 720 → 96 → 44 → 1
        """)
    }

    func testStoryAdvancesPerCrack() {
        XCTAssertEqual(intercept(forCracked: 1).from, "OPS-7, night shift")
        XCTAssertEqual(intercept(forCracked: 29).from, "OPS-7, night shift")
    }
}
