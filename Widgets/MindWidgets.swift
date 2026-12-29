import SwiftUI
import WidgetKit
import AppIntents

struct ToggleTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Aufgabe abhaken"
    @Parameter(title: "ID") var id: String
    init() {}
    init(id: UUID) { self.id = id.uuidString }

    @MainActor func perform() async throws -> some IntentResult {
        let store = MindStore()
        if let task = store.tasks.first(where: { $0.id.uuidString == id }) { store.toggleTask(task) }
        return .result()
    }
}

struct ToggleRoutineIntent: AppIntent {
    static let title: LocalizedStringResource = "Routine abhaken"
    @Parameter(title: "ID") var id: String
    init() {}
    init(id: UUID) { self.id = id.uuidString }

    @MainActor func perform() async throws -> some IntentResult {
        let store = MindStore()
        if let routine = store.routines.first(where: { $0.id.uuidString == id }) { store.completeRoutine(routine) }
        return .result()
    }
}

struct MindEntry: TimelineEntry {
    let date: Date
    let tasks: [MindTask]
    let routines: [MindRoutine]
    let streak: Int
    let today: String
}

struct MindConfig: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Mind"
}

struct MindProvider: AppIntentTimelineProvider {
    @MainActor private func entry() -> MindEntry {
        let store = MindStore()
        return MindEntry(date: .now, tasks: store.todayTasks.sorted { !$0.isDone && $1.isDone }, routines: store.routines, streak: store.currentStreak, today: store.todayKey)
    }

    func placeholder(in context: Context) -> MindEntry {
        MindEntry(date: .now, tasks: [], routines: [], streak: 0, today: "")
    }
    func snapshot(for configuration: MindConfig, in context: Context) async -> MindEntry { await entry() }
    func timeline(for configuration: MindConfig, in context: Context) async -> Timeline<MindEntry> {
        let midnight = Calendar.current.startOfDay(for: .now.addingTimeInterval(86400))
        return Timeline(entries: [await entry()], policy: .after(min(midnight, .now.addingTimeInterval(1800))))
    }
}

struct CheckRow: View {
    let title: String
    let done: Bool
    var body: some View {
        HStack {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").foregroundStyle(done ? .indigo : .secondary)
            Text(title).strikethrough(done).lineLimit(1)
            Spacer()
        }
        .font(.subheadline)
    }
}

struct TodayView: View {
    let entry: MindEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Heute").font(.headline)
            ForEach(entry.routines.prefix(3)) { routine in
                Button(intent: ToggleRoutineIntent(id: routine.id)) {
                    CheckRow(title: routine.name, done: routine.completedDates.contains(entry.today))
                }
            }
            Divider()
            ForEach(entry.tasks.prefix(6)) { task in
                Button(intent: ToggleTaskIntent(id: task.id)) { CheckRow(title: task.title, done: task.isDone) }
            }
            if entry.tasks.isEmpty { Text("Keine Aufgaben für heute").font(.caption).foregroundStyle(.secondary) }
            Spacer(minLength: 0)
        }
        .buttonStyle(.plain)
    }
}

struct CalendarGridView: View {
    let date: Date
    var body: some View {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .month, for: date)!.start
        let offset = (calendar.component(.weekday, from: start) + 5) % 7
        let days = calendar.range(of: .day, in: .month, for: date)!.count
        let today = calendar.component(.day, from: date)
        VStack(alignment: .leading, spacing: 4) {
            Text(date.formatted(.dateTime.month(.wide))).font(.headline).foregroundStyle(.red)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(0..<(offset + days), id: \.self) { index in
                    let day = index - offset + 1
                    Text(day > 0 ? "\(day)" : "")
                        .font(.system(size: 10))
                        .frame(width: 16, height: 16)
                        .background(day == today ? Color.red : .clear, in: Circle())
                        .foregroundStyle(day == today ? .white : .primary)
                }
            }
        }
    }
}

struct StreakView: View {
    let entry: MindEntry
    var body: some View {
        VStack(spacing: 6) {
            Text("🔥 \(entry.streak)").font(.largeTitle.bold())
            Text("Tage in Folge").font(.caption)
            Gauge(value: Double(entry.tasks.filter(\.isDone).count), in: 0...Double(max(entry.tasks.count, 1))) {
                Text("Heute")
            }
            .tint(.indigo)
        }
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "today", intent: MindConfig.self, provider: MindProvider()) {
            TodayView(entry: $0).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Heute")
        .description("Checkliste und Routinen abhaken")
        .supportedFamilies([.systemLarge])
    }
}

struct CalendarWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "calendar", intent: MindConfig.self, provider: MindProvider()) {
            CalendarGridView(date: $0.date).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Kalender")
        .supportedFamilies([.systemSmall])
    }
}

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "streak", intent: MindConfig.self, provider: MindProvider()) {
            StreakView(entry: $0).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Streak")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct MindWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        CalendarWidget()
        StreakWidget()
    }
}
