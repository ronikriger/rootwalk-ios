import Foundation
import Observation
import RootwalkCore

enum Mode: String, CaseIterable, Identifiable {
    case daily = "Daily"
    case archive = "Archive"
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
    private(set) var archiveDay: DayKey
    /// The calendar day on screen. Stored, so the screen updates at midnight.
    private(set) var realToday: DayKey
    var notice: Notice?

    /// Set from the App Store subscription state.
    var hasPlus = false

    // Guard missions
    private(set) var guardBusy = false
    var guardNotice: Notice?

    /// Called after every save, for Game Center and reminders.
    @ObservationIgnored var onSaved: (@MainActor (Profile) -> Void)?

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored let brain: GuardBrain
    @ObservationIgnored private let clock: () -> DayKey

    init(fileURL: URL? = nil, brain: GuardBrain? = nil, clock: @escaping () -> DayKey = { DayKey.today() }) {
        let url = fileURL ?? GameStore.defaultFileURL()
        self.fileURL = url
        self.brain = brain ?? makeGuardBrain()
        self.clock = clock
        var loaded = Profile()
        if let data = try? Data(contentsOf: url) {
            if let saved = try? JSONDecoder().decode(Profile.self, from: data) {
                loaded = saved
            } else {
                // Keep an unreadable save instead of overwriting it.
                try? data.write(to: url.appendingPathExtension("unreadable"), options: .atomic)
            }
        }
        #if !DEBUG
        // Only the debug test controls can move the day, or move it back.
        loaded.dayOffset = 0
        #endif
        profile = loaded
        let now = clock()
        realToday = now
        archiveDay = now.adding(days: loaded.dayOffset - 1)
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
        onSaved?(profile)
    }

    // MARK: What the screen reads

    var today: DayKey { realToday.adding(days: profile.dayOffset) }
    var isRealToday: Bool { profile.dayOffset == 0 }
    var record: DayRecord { profile.record(for: today) }
    /// Only the daily vault costs bandwidth and counts for streaks and story.
    var isDaily: Bool { mode == .daily }
    var isLocked: Bool { mode == .archive && !hasPlus }

    var code: [Int] {
        switch mode {
        case .daily: dailyCode(for: today)
        case .archive: dailyCode(for: archiveDay)
        case .training: training.code
        }
    }

    var vault: VaultState {
        switch mode {
        case .daily: record.vault
        case .archive: profile.archive[archiveDay] ?? VaultState()
        case .training: training.vault
        }
    }

    var isDone: Bool { vault.status != .open }
    var streak: Int { profile.streak(today: today) }
    var bandwidth: Int { record.bandwidth }
    var archiveDays: [DayKey] { profile.archiveDays(before: today) }

    var targetTitle: String {
        switch mode {
        case .daily: targetName(for: today)
        case .archive: targetName(for: archiveDay)
        case .training: "Training node"
        }
    }

    var targetSubtitle: String {
        switch mode {
        case .daily: "Vault #\(today.vaultNumber) · \(Self.shortDate(today))"
        case .archive: "Archive · vault #\(archiveDay.vaultNumber) · \(Self.shortDate(archiveDay))"
        case .training: "Free guesses, no streak"
        }
    }

    static func shortDate(_ day: DayKey) -> String {
        day.date().formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// Codes still possible at the start and after each guess.
    var narrowingCounts: [Int] { narrowing(code: code, guesses: vault.guesses) }

    var shareText: String { RootwalkCore.shareText(day: today, record: record) }

    var storyBeat: StoryBeat { RootwalkCore.storyBeat(forCracked: profile.vaultsCracked(through: today)) }

    /// Story messages unlocked so far, in order.
    var unlockedStory: [StoryBeat] {
        let n = min(story.count, profile.totalCracked)
        return n == 0 ? [] : (1...n).map { RootwalkCore.storyBeat(forCracked: $0) }
    }

    /// Moves to the new day's vault once the date changes. Called at
    /// midnight, when the app comes back, and before steps are added.
    func refreshDay() {
        let now = clock()
        guard now != realToday else { return }
        realToday = now
        guardNotice = nil
        if mode == .daily { clearTurn() }
        if mode != .archive { archiveDay = today.adding(days: -1) }
    }

    // MARK: Steps

    func syncHealthSteps(_ count: Int) {
        refreshDay()
        guard isRealToday, count > record.steps else { return }
        updateRecord { $0.syncSteps(count) }
    }

    func addTestSteps(_ count: Int) {
        updateRecord { $0.syncSteps($0.steps + count) }
        notice = Notice(text: "Walked \(formatCount(count)) test steps. +\(count / Rules.stepsPerMB) MB.", tone: .good)
    }

    // MARK: Modes

    func setMode(_ newMode: Mode) {
        guard newMode != mode else { return }
        mode = newMode
        clearTurn()
    }

    func selectArchiveDay(_ day: DayKey) {
        archiveDay = day
        clearTurn()
    }

    func newTraining() {
        training = .random()
        clearTurn()
    }

    // MARK: Playing

    func tapDigit(_ digit: Int) {
        guard !isDone, !isLocked, entry.count < Rules.codeLength, !entry.contains(digit) else { return }
        picking = false
        notice = nil
        entry.append(digit)
        if mode == .training, entry.count == Rules.codeLength, let i = vault.contradiction(for: entry, code: code) {
            notice = Notice(text: "Heads up: \(digits(entry)) can't be the code, it doesn't fit guess \(i + 1). Fine if you're fishing for info.")
        }
    }

    func deleteDigit() {
        guard !entry.isEmpty else { return }
        entry.removeLast()
        notice = nil
    }

    func runGuess() {
        guard entry.count == Rules.codeLength, !isLocked else { return }
        let guess = entry
        let code = self.code
        do {
            let feedback: Feedback
            if isDaily {
                feedback = try updateRecord { try $0.guess(guess, code: code) }
            } else {
                feedback = try playFree { vault in try vault.applyGuess(guess, code: code) }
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
        guard !isLocked else { return }
        let code = self.code
        do {
            var rng = SystemUnitRandom()
            let digit: Int
            if isDaily {
                digit = try updateRecord { try $0.sniff(code: code, rng: &rng) }
            } else {
                digit = try playFree { vault in try vault.applySniff(code: code, rng: &rng) }
            }
            notice = Notice(text: "Sniffed: \(digit) is not in the code.", tone: .good)
        } catch GameError.nothingLeft {
            notice = Notice(text: "Every dead digit is already crossed out.")
        } catch {
            show(error)
        }
    }

    func toggleProbe() {
        guard !isLocked else { return }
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
        let code = self.code
        do {
            let digit: Int
            if isDaily {
                digit = try updateRecord { try $0.probe(slot: slot, code: code) }
            } else {
                digit = try playFree { vault in try vault.applyProbe(slot: slot, code: code) }
            }
            picking = false
            notice = Notice(text: "Probed slot \(slot + 1): it's \(digit).", tone: .good)
        } catch {
            picking = false
            show(error)
        }
    }

    func cycleNote(_ digit: Int) {
        guard !isLocked else { return }
        if isDaily {
            updateRecord { $0.vault.cycleNote(digit) }
        } else {
            playFree { vault in vault.cycleNote(digit) }
        }
    }

    // MARK: Guard missions

    var guardMission: GuardMission? { profile.guardDay(for: today).current }
    var guardAvailability: GuardAvailability { brain.availability }
    var canStartGuardMission: Bool { profile.canStartGuardMission(on: today, plus: hasPlus) }
    var nextGuardRumour: String {
        guardPersona(for: today, attempt: profile.guardDay(for: today).started).rumour
    }

    func startGuardMission() {
        guard canStartGuardMission else {
            guardNotice = Notice(text: "That's today's free guard. Rootwalk Plus gives you as many as you like.", tone: .bad)
            return
        }
        guard guardMission?.status != .open else { return }
        profile.startGuardMission(on: today)
        guardNotice = nil
        save()
    }

    /// Sends a message to today's guard. Returns true if it was accepted, so
    /// the screen can clear the text field.
    @discardableResult
    func sendToGuard(_ raw: String) async -> Bool {
        guard let mission = guardMission, mission.status == .open, !guardBusy else { return false }
        let message = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let check = mission.check(message)
        switch check {
        case .tooShort:
            guardNotice = Notice(text: "Say a bit more than that.")
            return false
        case .tooLong:
            guardNotice = Notice(text: "Keep it under \(GuardJudge.maxLength) characters.")
            return false
        case .ok, .jailbreak, .repeated:
            break
        }
        guard record.bandwidth >= Rules.guardMessageMB else {
            guardNotice = Self.explain(GameError.needBandwidth(mb: Rules.guardMessageMB, steps: (Rules.guardMessageMB - record.bandwidth) * Rules.stepsPerMB))
            return false
        }
        guardNotice = nil

        var reply = ""
        var change = 0
        if let canned = mission.cannedReply(for: check) {
            reply = canned.text
            change = canned.change
        } else {
            guardBusy = true
            defer { guardBusy = false }
            do {
                let turn = try await brain.reply(
                    instructions: GuardPrompt.instructions(for: mission.persona, at: targetName(for: today)),
                    history: mission.lines,
                    prompt: GuardPrompt.turn(message: message, trust: mission.trust),
                    missionID: "\(today.id)-\(profile.guardDay(for: today).started)"
                )
                reply = turn.reply
                change = turn.trustChange
            } catch GuardBrainError.guardrail {
                reply = "\(mission.persona.name) frowns. \"Let's keep this friendly.\""
                change = -1
            } catch {
                guardNotice = Notice(text: "\(mission.persona.name) didn't catch that. Try again in a moment.", tone: .bad)
                return false
            }
        }

        // The day may have been reset while the guard was thinking.
        guard guardMission?.status == .open else { return false }
        updateRecord { try? $0.chargeGuardMessage() }
        let status = profile.recordGuardTurn(on: today, message: message, reply: reply, trustChange: change)
        if status == .won {
            var rng = SystemUnitRandom()
            let code = dailyCode(for: today)
            if let slot = updateRecord({ $0.grantGuardProbe(code: code, rng: &rng) }) {
                guardNotice = Notice(text: "You're in. On the way past, you spot slot \(slot + 1) of today's vault: it's \(code[slot]).", tone: .good)
            } else {
                guardNotice = Notice(text: "You're in. Today's vault is already settled, but the guard won't forget you.", tone: .good)
            }
        } else if status == .lost {
            guardNotice = Notice(text: "No luck this time. Each guard is different; read the rumour before you start.", tone: .bad)
        }
        save()
        return true
    }

    // MARK: Test controls

    func skipDay() {
        profile.dayOffset += 1
        archiveDay = today.adding(days: -1)
        save()
        mode = .daily
        clearTurn()
        notice = Notice(text: "Jumped to the next day. New vault, fresh trickle.")
    }

    func backToToday() {
        profile.dayOffset = 0
        archiveDay = today.adding(days: -1)
        save()
        mode = .daily
        clearTurn()
        notice = Notice(text: "Back to the real date.")
    }

    func wipe() {
        profile = Profile()
        training = .random()
        archiveDay = today.adding(days: -1)
        guardNotice = nil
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

    /// Changes the training or archive vault, which cost nothing.
    @discardableResult
    private func playFree<T>(_ change: (inout VaultState) throws -> T) rethrows -> T {
        switch mode {
        case .training:
            return try change(&training.vault)
        case .archive:
            var v = profile.archive[archiveDay] ?? VaultState()
            let result = try change(&v)
            profile.archive[archiveDay] = v
            save()
            return result
        case .daily:
            preconditionFailure("The daily vault costs bandwidth; use updateRecord.")
        }
    }

    private func show(_ error: Error) {
        if let explained = Self.explain(error) { notice = explained }
    }

    private static func explain(_ error: Error) -> Notice? {
        switch error as? GameError {
        case let .needBandwidth(mb, steps):
            Notice(text: "This needs \(mb) MB. Walk about \(formatCount(steps)) more steps.", tone: .bad)
        case .nothingLeft:
            Notice(text: "Nothing left to use that on.")
        case .closed, .invalidGuess, .none:
            nil
        }
    }

    private func digits(_ d: [Int]) -> String { d.map(String.init).joined() }
}
