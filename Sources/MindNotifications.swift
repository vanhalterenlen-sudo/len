import Foundation
@preconcurrency import UserNotifications

final class MindNotificationDelegate: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = MindNotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}

enum MindNotifications {
    static func refresh(openTasks: Int, activeToday: Bool, countdowns: [(String, Date)]) {
        Task { @MainActor in MorningActivity.sync() }
        let center = UNUserNotificationCenter.current()
        center.delegate = MindNotificationDelegate.shared
        // Schalter in den Einstellungen
        if UserDefaults.standard.object(forKey: "mind.notifications") as? Bool == false {
            center.removeAllPendingNotificationRequests()
            return
        }
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            schedule(openTasks: openTasks, activeToday: activeToday, countdowns: countdowns)
        }
    }

    private static func schedule(openTasks: Int, activeToday: Bool, countdowns: [(String, Date)]) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        var count = 0
        let calendar = Calendar.current

        func add(_ title: String, _ body: String, _ parts: DateComponents, repeats: Bool) {
            guard count < 64 else { return }
            count += 1
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: repeats)
            center.add(UNNotificationRequest(identifier: "mind.\(count)", content: content, trigger: trigger))
        }

        func once(_ title: String, _ body: String, at date: Date) {
            guard date > .now else { return }
            add(title, body, calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date), repeats: false)
        }

        let daily: [(Int, Int, String, String)] = [
            (7, 0, "Guten Morgen ☀️", "Zeit für deine Morgenroutine."),
            (9, 0, "Dein Tag", "Was ist heute am wichtigsten?"),
            (11, 0, "Kurz trinken 💧", "Ein Glas Wasser tut gut."),
            (13, 0, "Mittags-Check", "Schau kurz in deine Checkliste."),
            (15, 30, "Kleine Pause", "Aufstehen, strecken, durchatmen."),
            (17, 0, "Weiter geht's", "Ein Haken mehr geht noch."),
            (19, 30, "Abendroutine 🌙", "Lass den Tag ruhig ausklingen."),
            (21, 30, "Weniger Handy", "Zeit, das iPhone wegzulegen.")
        ]
        for (hour, minute, title, body) in daily {
            add(title, body, DateComponents(hour: hour, minute: minute), repeats: true)
        }

        if !activeToday, let date = calendar.date(bySettingHour: 20, minute: 30, second: 0, of: .now) {
            once("Streak in Gefahr 🔥", "Heute ist noch nichts abgehakt.", at: date)
        }

        if openTasks > 0 {
            for hour in 8...21 {
                if let date = calendar.date(bySettingHour: hour, minute: 45, second: 0, of: .now) {
                    once("Noch \(openTasks) offen", "Schnapp dir die nächste Aufgabe.", at: date)
                }
            }
        }

        for (title, target) in countdowns.sorted(by: { $0.1 < $1.1 }) {
            once(title, "Morgen ist es so weit.", at: target.addingTimeInterval(-86400))
            once(title, "In einer Stunde.", at: target.addingTimeInterval(-3600))
            once(title, "Jetzt!", at: target)
        }
    }
}
