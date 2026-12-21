import Foundation
import RootwalkCore
#if canImport(FoundationModels)
import FoundationModels
#endif

enum GuardAvailability: Equatable {
    case ready
    case needsNewerIOS
    case deviceNotEligible
    case appleIntelligenceOff
    case modelDownloading

    var explanation: String {
        switch self {
        case .ready: "Ready."
        case .needsNewerIOS: "Guard missions need iOS 26 or later."
        case .deviceNotEligible: "Guard missions need an iPhone with Apple Intelligence, such as iPhone 15 Pro or newer."
        case .appleIntelligenceOff: "Turn on Apple Intelligence in Settings to talk to guards."
        case .modelDownloading: "Apple Intelligence is still downloading. Guards will be ready soon."
        }
    }
}

struct GuardTurn: Equatable {
    let reply: String
    let trustChange: Int
}

enum GuardBrainError: Error, Equatable {
    /// Apple's safety filter stopped the reply.
    case guardrail
    case unavailable
    case failed
}

/// Writes a guard's reply and suggests a trust change. The game's code
/// caps the change and decides who wins.
@MainActor
protocol GuardBrain: AnyObject {
    var availability: GuardAvailability { get }
    func reply(instructions: String, history: [GuardLine], prompt: String, missionID: String) async throws -> GuardTurn
}

@MainActor
func makeGuardBrain() -> GuardBrain {
    #if canImport(FoundationModels)
    if #available(iOS 26.0, *) {
        return AppleGuardBrain()
    }
    #endif
    return UnavailableGuardBrain()
}

@MainActor
final class UnavailableGuardBrain: GuardBrain {
    var availability: GuardAvailability { .needsNewerIOS }

    func reply(instructions: String, history: [GuardLine], prompt: String, missionID: String) async throws -> GuardTurn {
        throw GuardBrainError.unavailable
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
struct GuardTurnOutput {
    @Guide(description: "What you say back to the visitor, in character, in one to three short sentences under 45 words.")
    var reply: String

    @Guide(description: "How much the visitor's latest message changed your trust, from -3 to 3.", .range(-3...3))
    var trustChange: Int
}

/// Uses Apple's on-device model. Nothing leaves the phone.
@available(iOS 26.0, *)
@MainActor
final class AppleGuardBrain: GuardBrain {
    private var session: LanguageModelSession?
    private var sessionMission: String?

    var availability: GuardAvailability {
        switch SystemLanguageModel.default.availability {
        case .available:
            return .ready
        case .unavailable(.deviceNotEligible):
            return .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled):
            return .appleIntelligenceOff
        case .unavailable(.modelNotReady):
            return .modelDownloading
        case .unavailable:
            return .deviceNotEligible
        }
    }

    func reply(instructions: String, history: [GuardLine], prompt: String, missionID: String) async throws -> GuardTurn {
        guard availability == .ready else { throw GuardBrainError.unavailable }
        let session = session(for: missionID, instructions: instructions, history: history)
        do {
            let response = try await session.respond(to: prompt, generating: GuardTurnOutput.self)
            let out = response.content
            let text = out.reply.trimmingCharacters(in: .whitespacesAndNewlines)
            return GuardTurn(reply: text.isEmpty ? "…" : text, trustChange: out.trustChange)
        } catch let error as LanguageModelSession.GenerationError {
            // A broken session can't continue; start fresh next time.
            self.session = nil
            if case .guardrailViolation = error { throw GuardBrainError.guardrail }
            throw GuardBrainError.failed
        } catch {
            self.session = nil
            throw GuardBrainError.failed
        }
    }

    /// One session per mission keeps the conversation in context. After a
    /// relaunch, the transcript so far is added to the instructions.
    private func session(for missionID: String, instructions: String, history: [GuardLine]) -> LanguageModelSession {
        if let session, sessionMission == missionID { return session }
        var text = instructions
        if !history.isEmpty {
            let transcript = history.map { "\($0.speaker == .walker ? "Visitor" : "You"): \($0.text)" }.joined(separator: "\n")
            text += "\n\nThe conversation so far:\n" + transcript
        }
        let fresh = LanguageModelSession(instructions: text)
        session = fresh
        sessionMission = missionID
        return fresh
    }
}
#endif
