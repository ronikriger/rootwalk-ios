import Foundation
import Observation
import RootwalkCore
import UserNotifications

/// Two gentle local reminders, only if the player turns them on: one in the
/// evening while today's vault is still open, one in the morning when the
/// next vault opens. Nothing is sent from a server.
@MainActor
@Observable
final class Reminders {
    private(set) var isOn: Bool
    private(set) var blockedInSettings = false

    static let eveningHour = 19
    static let morningHour = 8
    static let morningMinute = 30

    init() {
        isOn = UserDefaults.standard.bool(forKey: "reminders.on")
    }

    func setOn(_ on: Bool, profile: Profile) async {
        if on {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            blockedInSettings = !granted
            isOn = granted
        } else {
            isOn = false
        }
        UserDefaults.standard.set(isOn, forKey: "reminders.on")
        reschedule(profile: profile)
    }

    func reschedule(profile: Profile) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["rootwalk.evening", "rootwalk.morning"])
        guard isOn else { return }

        let cal = DayKey.localGregorian
        let now = Date()
        let today = DayKey.today()
        let record = profile.record(for: today)

        if record.vault.status == .open,
           let evening = cal.date(bySettingHour: Reminders.eveningHour, minute: 0, second: 0, of: now),
           evening > now {
            let content = UNMutableNotificationContent()
            content.title = "Vault #\(today.vaultNumber) is still open"
            content.body = "You've got \(record.bandwidth) MB charged. A short walk tops it up before midnight."
            add(center, id: "rootwalk.evening", content: content, at: evening, calendar: cal)
        }

        let tomorrow = today.adding(days: 1)
        if let morning = cal.date(bySettingHour: Reminders.morningHour, minute: Reminders.morningMinute, second: 0, of: tomorrow.date()) {
            let content = UNMutableNotificationContent()
            content.title = "New vault: \(targetName(for: tomorrow))"
            content.body = "Vault #\(tomorrow.vaultNumber) just opened. Your bandwidth fills up as you walk."
            add(center, id: "rootwalk.morning", content: content, at: morning, calendar: cal)
        }
    }

    private func add(_ center: UNUserNotificationCenter, id: String, content: UNMutableNotificationContent, at date: Date, calendar: Calendar) {
        content.sound = .default
        var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        parts.calendar = calendar
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
