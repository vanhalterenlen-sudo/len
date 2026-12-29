import Foundation
import Observation

struct LenTask: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var dueDate: Date?
    var isDone: Bool
}

struct LenHabit: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var frequency: String
    var completedToday: Bool
}

struct LenRoutine: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var steps: [String]
}

struct LenCountdown: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var targetDate: Date

    var remainingText: String {
        let seconds = max(0, Int(targetDate.timeIntervalSinceNow))
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        if days > 0 { return "(days)t (hours)h" }
        return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }
}

struct LenGoal: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var progress: Double
}

@MainActor
@Observable
final class LenStore {
    var tasks: [LenTask] = []
    var habits: [LenHabit] = [
        LenHabit(id: UUID(), name: "Wasser trinken", frequency: "Täglich", completedToday: false),
        LenHabit(id: UUID(), name: "Bewegen", frequency: "Täglich", completedToday: false),
        LenHabit(id: UUID(), name: "Lesen", frequency: "Täglich", completedToday: false)
    ]
    var routines: [LenRoutine] = [
        LenRoutine(id: UUID(), name: "Morgenroutine", steps: ["Aufstehen", "Wasser trinken", "Bewegen", "Tagesplan prüfen"]),
        LenRoutine(id: UUID(), name: "Abendroutine", steps: ["Aufgaben abschließen", "Morgen vorbereiten", "Schlafen"])
    ]
    var countdowns: [LenCountdown] = [
        LenCountdown(id: UUID(), title: "Neues Ziel", targetDate: Calendar.current.date(byAdding: .day, value: 7, to: .now)!)
    ]
    var goals: [LenGoal] = [
        LenGoal(id: UUID(), title: "Fitness", progress: 0),
        LenGoal(id: UUID(), title: "Produktivität", progress: 0),
        LenGoal(id: UUID(), title: "Persönlich", progress: 0)
    ]

    private let tasksKey = "len.tasks"

    init() {
        load()
    }

    var nextCountdown: LenCountdown? {
        countdowns.filter { $0.targetDate > .now }.min { $0.targetDate < $1.targetDate }
    }

    func addTask(title: String) {
        tasks.append(LenTask(id: UUID(), title: title, dueDate: nil, isDone: false))
        save()
    }

    func toggleTask(_ task: LenTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].isDone.toggle()
        save()
    }

    func deleteTask(_ task: LenTask) {
        tasks.removeAll { $0.id == task.id }
        save()
    }

    func deleteTasks(at offsets: IndexSet) {
        tasks.remove(atOffsets: offsets)
        save()
    }

    func toggleHabit(_ habit: LenHabit) {
        guard let index = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        habits[index].completedToday.toggle()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: tasksKey),
              let decoded = try? JSONDecoder().decode([LenTask].self, from: data) else { return }
        tasks = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tasks) {
            UserDefaults.standard.set(data, forKey: tasksKey)
        }
    }
}
