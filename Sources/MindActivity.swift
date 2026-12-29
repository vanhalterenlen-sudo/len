import Foundation
import ActivityKit
import AppIntents

struct RoutineAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var done: [Bool]
    }
    var routineID: String
    var name: String
    var steps: [String]
    var day: String
}

struct ToggleStepIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Schritt abhaken"
    @Parameter(title: "Schritt") var index: Int
    init() {}
    init(index: Int) { self.index = index }

    func perform() async throws -> some IntentResult {
        for activity in Activity<RoutineAttributes>.activities where activity.activityState == .active {
            var state = activity.content.state
            guard state.done.indices.contains(index) else { continue }
            state.done[index].toggle()
            await activity.update(ActivityContent(state: state, staleDate: nil))
            if state.done.allSatisfy({ $0 }) {
                await MorningActivity.complete(activity.attributes.routineID)
            }
        }
        return .result()
    }
}

enum MorningActivity {
    @MainActor static func complete(_ id: String) {
        let store = MindStore()
        if let routine = store.routines.first(where: { $0.id.uuidString == id }), !store.isRoutineDoneToday(routine) {
            store.completeRoutine(routine)
        }
    }

    private struct Saved: Decodable { let routines: [MindRoutine] }

    // Liest direkt aus dem Speicher, ohne einen neuen MindStore anzulegen
    private static func morningRoutine() -> MindRoutine? {
        let renamed = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        let group = (renamed + ["group.de.mind.app"]).first { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
        let defaults = group.flatMap { UserDefaults(suiteName: $0) } ?? .standard
        guard let data = defaults.data(forKey: "mind.state"),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
        return saved.routines.first { $0.name.localizedCaseInsensitiveContains("morg") } ?? saved.routines.first
    }

    // Plant die Karte für den nächsten Morgen um 7 Uhr, zwischen 5 und 11 Uhr startet sie sofort
    @MainActor static func sync() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled,
              let routine = morningRoutine(), !routine.steps.isEmpty else { return }
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: .now)
        let today = MindStore.dayKey(.now)
        let now = (5..<11).contains(hour) && !routine.completedDates.contains(today)
        guard let next = calendar.nextDate(after: .now, matching: DateComponents(hour: 7, minute: 0), matchingPolicy: .nextTime) else { return }
        let day = now ? today : MindStore.dayKey(next)
        // iOS begrenzt die Datenmenge einer Live-Aktivität, deshalb höchstens 30 Schritte
        let steps = Array(routine.steps.prefix(30))
        let all = Activity<RoutineAttributes>.activities
        if all.contains(where: { $0.attributes.day == day && $0.attributes.steps == steps }) { return }

        for old in all where old.attributes.day < today || old.attributes.day == day {
            let id = old.id
            Task {
                for activity in Activity<RoutineAttributes>.activities where activity.id == id {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
        }
        let attributes = RoutineAttributes(routineID: routine.id.uuidString, name: routine.name, steps: steps, day: day)
        let content = ActivityContent(state: RoutineAttributes.ContentState(done: steps.map { _ in false }), staleDate: nil)
        if now {
            _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        } else {
            let alert = AlertConfiguration(title: "Guten Morgen", body: "Deine Morgenroutine wartet.", sound: .default)
            _ = try? Activity.request(attributes: attributes, content: content, pushType: nil, style: .standard, alertConfiguration: alert, start: next)
        }
    }
}
