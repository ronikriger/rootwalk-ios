import Foundation
import Observation
import RootwalkCore

enum Mode: String, CaseIterable, Identifiable {
    case daily = "Daily vault"
    case training = "Training"

    var id: String { rawValue }
}

struct Notice: Equatable {
    enum Tone { case plain, good, bad }
    var text: String
    var tone: Tone = .plain
}

/// The game's state and every action a player can take. Rules live in
/// RootwalkCore; this class wires them to the screen and saves progress.
@MainActor
@Observable
final class GameStore {
    private(set) var profile: Profile
    private(set) var mode: Mode = .daily
    private(set) var entry: [Int] = []
    private(set) var training = TrainingRun.random()
    private(set) var picking = false
    var notice: Notice?

    @ObservationIgnored private let fileURL: URL

    init(fileURL: URL? = nil) {
        let url = fileURL ?? GameStore.defaultFileURL()
        self.fileURL = url
        if let data = try? Data(contentsOf: url), let saved = try? JSONDecoder().decode(Profile.self, from: data) {
            profile = saved
        } else {
            profile = Profile()
        }
    }

    nonisolated static func defaultFileURL() -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("rootwalk.json")
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(profile).write(to: fileURL, options: .atomic)
        } catch {
            print("Rootwalk could not save: \(error)")
        }
    }

    // MARK: What the screen reads

    var today: DayKey { DayKey.today().adding(days: profile.dayOffset) }
    var isRealToday: Bool { profile.dayOffset == 0 }
    var record: DayRecord { profile.record(for: today) }
    var isDaily: Bool { mode == .daily }
    var code: [Int] { isDaily ? dailyCode(for: today) : training.code }
    var vault: VaultState { isDaily ? record.vault : training.vault }
    var isDone: Bool { vault.status != .open }
    var streak: Int { profile.streak(today: today) }
    var bandwidth: Int { record.bandwidth }

    var targetTitle: String { isDaily ? targetName(for: today) : "Training node" }
    var targetSubtitle: String {
        guard isDaily else { return "Free guesses, no streak" }
        let date = today.date().formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        return "Vault #\(today.vaultNumber) · \(date)"
    }

    /// Codes still possible at the start and after each guess.
    var narrowingCounts: [Int] { narrowing(code: code, guesses: vault.guesses) }

    var shareText: String { RootwalkCore.shareText(day: today, record: record) }

    var intercept: Intercept { RootwalkCore.intercept(forCracked: profile.vaultsCracked(through: today)) }

    // MARK: Steps

    func syncHealthSteps(_ count: Int) {
        guard isRealToday, count > record.steps else { return }
        updateRecord { $0.syncSteps(count) }
    }

    func addTestSteps(_ count: Int) {
        updateRecord { $0.syncSteps($0.steps + count) }
        notice = Notice(text: "Walked \(formatCount(count)) test steps. +\(count / Rules.stepsPerMB) MB.", tone: .good)
    }

    // MARK: Playing

    func tapDigit(_ digit: Int) {
        guard !isDone, entry.count < Rules.codeLength, !entry.contains(digit) else { return }
        picking = false
        notice = nil
        entry.append(digit)
        if !isDaily, entry.count == Rules.codeLength, let i = vault.contradiction(for: entry, code: code) {
            notice = Notice(text: "Heads up: \(digits(entry)) can't be the code, it doesn't fit guess \(i + 1). Fine if you're fishing for info.")
        }
    }

    func deleteDigit() {
        guard !entry.isEmpty else { return }
        entry.removeLast()
        notice = nil
    }

    func runGuess() {
        guard entry.count == Rules.codeLength else { return }
        let guess = entry
        do {
            let feedback: Feedback
            if isDaily {
                let code = self.code
                feedback = try updateRecord { try $0.guess(guess, code: code) }
            } else {
                feedback = try training.guess(guess)
            }
            entry = []
            picking = false
            let v = vault
            if feedback.isSolved {
                notice = Notice(text: "Cracked in \(v.guesses.count). You're in.", tone: .good)
            } else if v.status == .lost {
                notice = Notice(text: "Traced. The code was \(digits(code)).", tone: .bad)
            } else {
                let cost = isDaily ? "; the next costs \(v.nextGuessCost) MB" : ""
                notice = Notice(text: "\(feedback.locked) locked, \(feedback.loose) loose. \(v.triesLeft) tries before the trace closes\(cost).")
            }
        } catch {
            show(error)
        }
    }

    func sniff() {
        do {
            let digit: Int
            if isDaily {
                let code = self.code
                digit = try updateRecord { record in
                    var rng = SystemUnitRandom()
                    return try record.sniff(code: code, rng: &rng)
                }
            } else {
                digit = try training.sniff()
            }
            notice = Notice(text: "Sniffed: \(digit) is not in the code.", tone: .good)
        } catch GameError.nothingLeft {
            notice = Notice(text: "Every dead digit is already crossed out.")
        } catch {
            show(error)
        }
    }

    func toggleProbe() {
        if picking {
            picking = false
            notice = nil
            return
        }
        guard (0..<Rules.codeLength).contains(where: { vault.probed[$0] == nil }) else {
            notice = Notice(text: "Every slot is already probed.")
            return
        }
        if isDaily, bandwidth < Rules.probeMB {
            show(GameError.needBandwidth(mb: Rules.probeMB, steps: (Rules.probeMB - bandwidth) * Rules.stepsPerMB))
            return
        }
        picking = true
        notice = Notice(text: "Tap the slot you want to probe.")
    }

    func canPick(slot: Int) -> Bool {
        picking && !isDone && vault.probed[slot] == nil
    }

    func probe(slot: Int) {
        guard canPick(slot: slot) else { return }
        do {
            let digit: Int
            if isDaily {
                let code = self.code
                digit = try updateRecord { try $0.probe(slot: slot, code: code) }
            } else {
                digit = try training.probe(slot: slot)
            }
            picking = false
            notice = Notice(text: "Probed slot \(slot + 1): it's \(digit).", tone: .good)
        } catch {
            picking = false
            show(error)
        }
    }

    func cycleNote(_ digit: Int) {
        if isDaily {
            updateRecord { $0.vault.cycleNote(digit) }
        } else {
            training.vault.cycleNote(digit)
        }
    }

    func setMode(_ newMode: Mode) {
        guard newMode != mode else { return }
        mode = newMode
        clearTurn()
    }

    func newTraining() {
        training = .random()
        clearTurn()
    }

    // MARK: Test controls

    func skipDay() {
        profile.dayOffset += 1
        save()
        mode = .daily
        clearTurn()
        notice = Notice(text: "Jumped to the next day. New vault, fresh trickle.")
    }

    func backToToday() {
        profile.dayOffset = 0
        save()
        mode = .daily
        clearTurn()
        notice = Notice(text: "Back to the real date.")
    }

    func wipe() {
        profile = Profile()
        training = .random()
        save()
        mode = .daily
        clearTurn()
        notice = Notice(text: "Progress wiped.")
    }

    // MARK: Helpers

    private func clearTurn() {
        entry = []
        picking = false
        notice = nil
    }

    /// Changes today's record and saves it. If the change throws, nothing is kept.
    @discardableResult
    private func updateRecord<T>(_ change: (inout DayRecord) throws -> T) rethrows -> T {
        let day = today
        var r = profile.record(for: day)
        let result = try change(&r)
        profile.days[day] = r
        save()
        return result
    }

    private func show(_ error: Error) {
        switch error as? GameError {
        case let .needBandwidth(mb, steps):
            notice = Notice(text: "This needs \(mb) MB. Walk about \(formatCount(steps)) more steps.", tone: .bad)
        case .nothingLeft:
            notice = Notice(text: "Nothing left to use that on.")
        case .closed, .invalidGuess, .none:
            break
        }
    }

    private func digits(_ d: [Int]) -> String { d.map(String.init).joined() }
}
