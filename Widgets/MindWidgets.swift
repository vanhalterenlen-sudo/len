import SwiftUI
import WidgetKit
import AppIntents
import ActivityKit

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
    var done: Int { tasks.filter(\.isDone).count }
    var open: Int { tasks.count - done }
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
            Spacer(minLength: 0)
        }
        .font(.subheadline)
    }
}

struct ListView: View {
    let entry: MindEntry
    let title: String
    let routines: Int
    let tasks: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            ForEach(entry.routines.prefix(routines)) { routine in
                Button(intent: ToggleRoutineIntent(id: routine.id)) {
                    CheckRow(title: routine.name, done: routine.completedDates.contains(entry.today))
                }
            }
            ForEach(entry.tasks.prefix(tasks)) { task in
                Button(intent: ToggleTaskIntent(id: task.id)) { CheckRow(title: task.title, done: task.isDone) }
            }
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

struct ProgressRing: View {
    let entry: MindEntry
    var body: some View {
        Gauge(value: Double(entry.done), in: 0...Double(max(entry.tasks.count, 1))) {
            Text("Heute")
        } currentValueLabel: {
            Text("\(entry.done)")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(.indigo)
    }
}

@MainActor
func mindWidget<V: View>(_ kind: String, _ name: String, _ families: [WidgetFamily], @ViewBuilder view: @escaping @MainActor (MindEntry) -> V) -> some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: MindConfig.self, provider: MindProvider()) { entry in
        view(entry).containerBackground(.background, for: .widget)
    }
    .configurationDisplayName(name)
    .supportedFamilies(families)
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        mindWidget("today", "Heute", [.systemLarge]) { ListView(entry: $0, title: "Heute", routines: 3, tasks: 7) }
    }
}
struct RoutineWidget: Widget {
    var body: some WidgetConfiguration {
        mindWidget("routine", "Routinen", [.systemSmall, .systemMedium]) { ListView(entry: $0, title: "Routinen", routines: 4, tasks: 0) }
    }
}
struct TaskWidget: Widget {
    var body: some WidgetConfiguration {
        mindWidget("tasks", "Aufgaben", [.systemSmall, .systemMedium]) { ListView(entry: $0, title: "Aufgaben", routines: 0, tasks: 4) }
    }
}
struct CalendarWidget: Widget {
    var body: some WidgetConfiguration {
        mindWidget("calendar", "Kalender", [.systemSmall]) { CalendarGridView(date: $0.date) }
    }
}
struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        mindWidget("streak", "Streak", [.systemSmall]) { entry in
            VStack(spacing: 6) {
                Text("🔥 \(entry.streak)").font(.largeTitle.bold())
                Text("Tage in Folge").font(.caption)
            }
        }
    }
}
struct RingWidget: Widget {
    var body: some WidgetConfiguration {
        mindWidget("ring", "Fortschritt", [.accessoryCircular]) { ProgressRing(entry: $0) }
    }
}
struct NextWidget: Widget {
    var body: some WidgetConfiguration {
        mindWidget("next", "Nächste Aufgabe", [.accessoryRectangular, .accessoryInline]) { entry in
            Text(entry.tasks.first { !$0.isDone }?.title ?? "Alles erledigt").lineLimit(2)
        }
    }
}
struct OpenWidget: Widget {
    var body: some WidgetConfiguration {
        mindWidget("open", "Offene Aufgaben", [.accessoryCircular]) { entry in
            VStack {
                Text("\(entry.open)").font(.title.bold())
                Text("offen").font(.caption2)
            }
        }
    }
}

// Zeigt 8 Schritte in zwei Spalten; offene zuerst, damit nach dem Abhaken die nächsten nachrücken
struct RoutineCardView: View {
    let name: String
    let steps: [String]
    let done: [Bool]

    private func isDone(_ index: Int) -> Bool { done.indices.contains(index) && done[index] }

    var body: some View {
        let open = steps.indices.filter { !isDone($0) }
        let visible = (open + steps.indices.filter { isDone($0) }).prefix(8)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name).font(.headline).lineLimit(1)
                Spacer()
                Text("\(steps.count - open.count)/\(steps.count)").font(.subheadline.monospacedDigit())
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(Array(visible), id: \.self) { index in
                    Button(intent: ToggleStepIntent(index: index)) {
                        CheckRow(title: steps[index], done: isDone(index))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
    }
}

struct MorningLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RoutineAttributes.self) { context in
            RoutineCardView(name: context.attributes.name, steps: context.attributes.steps, done: context.state.done)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { Text(context.attributes.name) }
            } compactLeading: {
                Image(systemName: "sun.max.fill")
            } compactTrailing: {
                Text("\(context.state.done.filter { $0 }.count)/\(context.state.done.count)")
            } minimal: {
                Image(systemName: "sun.max.fill")
            }
        }
    }
}

@main
struct MindWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        RoutineWidget()
        TaskWidget()
        CalendarWidget()
        StreakWidget()
        RingWidget()
        NextWidget()
        OpenWidget()
        MorningLiveActivity()
    }
}
