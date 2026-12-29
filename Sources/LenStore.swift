import Foundation
import Observation
import UIKit
import WidgetKit

struct MindCategory: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
}

struct MindTask: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var categoryID: UUID
    var dueDate: Date?
    var isDone: Bool
}

struct MindRoutine: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var steps: [String]
    var completedDates: [String]
}

struct MindCountdown: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var targetDate: Date

    var remainingText: String {
        let seconds = max(0, Int(targetDate.timeIntervalSinceNow))
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        if days > 0 { return "\(days)t \(hours)h" }
        return String(format: "%02d:%02d:%02d", hours, (seconds % 3600) / 60, seconds % 60)
    }
}

struct MindGoal: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var progress: Double
}

@MainActor
@Observable
final class MindStore {
    var categories: [MindCategory] = ["Persönlich", "Arbeit", "Schule"].map { MindCategory(id: UUID(), name: $0) }
    var tasks: [MindTask] = []
    var routines: [MindRoutine] = []
    var countdowns: [MindCountdown] = []
    var goals: [MindGoal] = []

    private let stateKey = "mind.state"

    // Gemeinsamer Speicher für App und Widgets. Sideload-Tools wie AltStore benennen die Gruppe um.
    private var defaults: UserDefaults {
        let renamed = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        for group in renamed + ["group.de.mind.app"] where FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil {
            if let shared = UserDefaults(suiteName: group) { return shared }
        }
        return .standard
    }

    private var isExtension: Bool { Bundle.main.bundlePath.hasSuffix(".appex") }

    init() {
        load()
        guard !isExtension else { return }
        refreshNotifications()
        // Änderungen aus den Widgets übernehmen
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.load()
                self?.refreshNotifications()
            }
        }
    }

    var nextCountdown: MindCountdown? {
        countdowns.filter { $0.targetDate > .now }.min { $0.targetDate < $1.targetDate }
    }

    var todayKey: String { Self.dayKey(.now) }

    var todayTasks: [MindTask] {
        tasks.filter { $0.dueDate.map { Calendar.current.isDateInToday($0) } ?? true }
    }

    var currentStreak: Int {
        var streak = 0
        var date = Calendar.current.startOfDay(for: .now)
        if !activityDays.contains(todayKey) {
            date = Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date
        }
        while activityDays.contains(Self.dayKey(date)) {
            streak += 1
            guard let previous = Calendar.current.date(byAdding: .day, value: -1, to: date) else { break }
            date = previous
        }
        return streak
    }

    private var activityDays: Set<String> {
        var days = Set(tasks.filter { $0.isDone }.map { Self.dayKey($0.dueDate ?? .now) })
        routines.forEach { days.formUnion($0.completedDates) }
        return days
    }

    func addCategory(name: String) {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        categories.append(MindCategory(id: UUID(), name: value))
        save()
    }

    func addRoutine(name: String, steps: [String]) {
        let routineName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSteps = steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !routineName.isEmpty else { return }
        routines.append(MindRoutine(id: UUID(), name: routineName, steps: cleanSteps, completedDates: []))
        save()
    }

    func deleteRoutine(_ routine: MindRoutine) {
        routines.removeAll { $0.id == routine.id }
        save()
    }

    func addTask(title: String, categoryID: UUID) {
        let value = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        tasks.append(MindTask(id: UUID(), title: value, categoryID: categoryID, dueDate: .now, isDone: false))
        save()
    }

    func toggleTask(_ task: MindTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].isDone.toggle()
        if tasks[index].isDone { tasks[index].dueDate = .now }
        save()
    }

    func deleteTask(_ task: MindTask) {
        tasks.removeAll { $0.id == task.id }
        save()
    }

    func completeRoutine(_ routine: MindRoutine) {
        guard let index = routines.firstIndex(where: { $0.id == routine.id }) else { return }
        let key = todayKey
        if routines[index].completedDates.contains(key) {
            routines[index].completedDates.removeAll { $0 == key }
        } else {
            routines[index].completedDates.append(key)
        }
        save()
    }

    func isRoutineDoneToday(_ routine: MindRoutine) -> Bool {
        routine.completedDates.contains(todayKey)
    }

    func deleteTasks(at offsets: IndexSet) {
        tasks.remove(atOffsets: offsets)
        save()
    }

    private func load() {
        guard let data = defaults.data(forKey: stateKey) ?? UserDefaults.standard.data(forKey: stateKey),
              let state = try? JSONDecoder().decode(MindState.self, from: data) else { return }
        categories = state.categories
        tasks = state.tasks
        routines = state.routines
        countdowns = state.countdowns
        goals = state.goals
        // Offene Aufgaben von früher wandern auf heute
        for index in tasks.indices where !tasks[index].isDone {
            if let due = tasks[index].dueDate, due < Calendar.current.startOfDay(for: .now) {
                tasks[index].dueDate = .now
            }
        }
    }

    private func save() {
        let state = MindState(categories: categories, tasks: tasks, routines: routines, countdowns: countdowns, goals: goals)
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: stateKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
        if !isExtension { refreshNotifications() }
    }

    private func refreshNotifications() {
        MindNotifications.refresh(
            openTasks: todayTasks.filter { !$0.isDone }.count,
            activeToday: activityDays.contains(todayKey),
            countdowns: countdowns.map { ($0.title, $0.targetDate) }
        )
    }

    static func dayKey(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

private struct MindState: Codable {
    let categories: [MindCategory]
    let tasks: [MindTask]
    let routines: [MindRoutine]
    let countdowns: [MindCountdown]
    let goals: [MindGoal]
}
