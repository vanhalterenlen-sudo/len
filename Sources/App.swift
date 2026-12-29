import SwiftUI

@main
struct LenApp: App {
    @State private var store = LenStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .preferredColorScheme(.light)
        }
    }
}

struct ContentView: View {
    @Environment(LenStore.self) private var store
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayView()
                .tabItem { Label("Heute", systemImage: "house.fill") }
                .tag(0)

            PlanView()
                .tabItem { Label("Plan", systemImage: "checklist") }
                .tag(1)

            CalendarScreen()
                .tabItem { Label("Kalender", systemImage: "calendar") }
                .tag(2)

            GoalsView()
                .tabItem { Label("Ziele", systemImage: "target") }
                .tag(3)

            MoreView()
                .tabItem { Label("Mehr", systemImage: "ellipsis") }
                .tag(4)
        }
        .tint(.black)
    }
}

struct TodayView: View {
    @Environment(LenStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(greeting)
                        .font(.largeTitle.bold())

                    Text("Alles an einem Ort.")
                        .foregroundStyle(.secondary)

                    DashboardCard(title: "Heute", icon: "sun.max") {
                        HStack {
                            Metric(title: "Aufgaben", value: "\(store.tasks.filter { !$0.isDone }.count)")
                            Metric(title: "Gewohnheiten", value: "\(store.habits.filter { $0.completedToday }.count)/\(store.habits.count)")
                            Metric(title: "Ziele", value: "\(store.goals.count)")
                        }
                    }

                    if let next = store.nextCountdown {
                        DashboardCard(title: next.title, icon: "timer") {
                            Text(next.remainingText)
                                .font(.system(size: 34, weight: .semibold, design: .rounded))
                        }
                    }

                    DashboardCard(title: "Nächste Aufgaben", icon: "checkmark.circle") {
                        if store.tasks.isEmpty {
                            Text("Noch keine Aufgaben.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(store.tasks.filter { !$0.isDone }.prefix(4)) { task in
                                TaskRow(task: task)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Len")
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        if hour < 12 { return "Guten Morgen" }
        if hour < 18 { return "Guten Tag" }
        return "Guten Abend"
    }
}

struct PlanView: View {
    @Environment(LenStore.self) private var store
    @State private var showingTask = false

    var body: some View {
        NavigationStack {
            List {
                Section("Aufgaben") {
                    ForEach(store.tasks) { task in
                        TaskRow(task: task)
                            .swipeActions {
                                Button(role: .destructive) { store.deleteTask(task) } label: {
                                    Label("Löschen", systemImage: "trash")
                                }
                            }
                    }
                    .onDelete { offsets in
                        store.deleteTasks(at: offsets)
                    }
                }

                Section("Gewohnheiten") {
                    ForEach(store.habits) { habit in
                        Button {
                            store.toggleHabit(habit)
                        } label: {
                            HStack {
                                Image(systemName: habit.completedToday ? "checkmark.circle.fill" : "circle")
                                Text(habit.name)
                                Spacer()
                                Text(habit.frequency)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }

                Section("Routinen") {
                    ForEach(store.routines) { routine in
                        NavigationLink(routine.name) {
                            RoutineDetailView(routine: routine)
                        }
                    }
                }

                Section("Countdowns") {
                    ForEach(store.countdowns) { countdown in
                        NavigationLink {
                            CountdownDetailView(countdown: countdown)
                        } label: {
                            HStack {
                                Image(systemName: "timer")
                                Text(countdown.title)
                                Spacer()
                                Text(countdown.remainingText)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Plan")
            .toolbar {
                Button {
                    showingTask = true
                } label: {
                    Image(systemName: "plus")
                }
            }
            .sheet(isPresented: $showingTask) {
                NewTaskView()
            }
        }
    }
}

struct CalendarScreen: View {
    @State private var service = CalendarService()

    var body: some View {
        NavigationStack {
            List {
                if service.events.isEmpty {
                    ContentUnavailableView(
                        "Keine Termine",
                        systemImage: "calendar",
                        description: Text("Erlaube Len den Zugriff auf deinen Apple-Kalender.")
                    )
                } else {
                    ForEach(service.events) { event in
                        VStack(alignment: .leading) {
                            Text(event.title).font(.headline)
                            Text(event.date.formatted(date: .abbreviated, time: .shortened))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Kalender")
            .toolbar {
                Button("Synchronisieren") {
                    Task { await service.load() }
                }
            }
            .task {
                await service.load()
            }
        }
    }
}

struct GoalsView: View {
    @Environment(LenStore.self) private var store

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.goals) { goal in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(goal.title).font(.headline)
                            Spacer()
                            Text("\(Int(goal.progress * 100))%")
                                .foregroundStyle(.secondary)
                        }
                        ProgressView(value: goal.progress)
                    }
                }
            }
            .navigationTitle("Ziele")
        }
    }
}

struct MoreView: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Einstellungen") { SettingsScreen() }
                NavigationLink("Mail") { MailScreen() }
                NavigationLink("Erinnerungen") { RemindersScreen() }
            }
            .navigationTitle("Mehr")
        }
    }
}

struct DashboardCard<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon)
                .font(.headline)
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(.black.opacity(0.08))
        }
    }
}

struct Metric: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading) {
            Text(value).font(.title2.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TaskRow: View {
    @Environment(LenStore.self) private var store
    let task: LenTask

    var body: some View {
        Button {
            store.toggleTask(task)
        } label: {
            HStack {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                VStack(alignment: .leading) {
                    Text(task.title)
                    if let date = task.dueDate {
                        Text(date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .foregroundStyle(.primary)
        }
    }
}

struct NewTaskView: View {
    @Environment(LenStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Aufgabe", text: $title)
            }
            .navigationTitle("Neue Aufgabe")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hinzufügen") {
                        store.addTask(title: title)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct RoutineDetailView: View {
    let routine: LenRoutine
    var body: some View {
        List(routine.steps, id: \.self) { Text($0) }
            .navigationTitle(routine.name)
    }
}

struct CountdownDetailView: View {
    let countdown: LenCountdown
    var body: some View {
        VStack(spacing: 16) {
            Text(countdown.title).font(.title.bold())
            Text(countdown.remainingText)
                .font(.system(size: 56, weight: .bold, design: .rounded))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SettingsScreen: View {
    var body: some View {
        Form {
            Section("Len") {
                Text("Deine zentrale persönliche App")
            }
            Section("Integrationen") {
                Label("Apple Kalender", systemImage: "calendar")
                Label("Erinnerungen", systemImage: "checklist")
                Label("Mail", systemImage: "envelope")
                Label("Apple Health", systemImage: "heart.fill")
            }
        }
        .navigationTitle("Einstellungen")
    }
}

struct MailScreen: View {
    var body: some View {
        ContentUnavailableView(
            "Mail",
            systemImage: "envelope",
            description: Text("Len kann später direkt den Apple-Mail-Composer öffnen.")
        )
        .navigationTitle("Mail")
    }
}

struct RemindersScreen: View {
    var body: some View {
        ContentUnavailableView(
            "Erinnerungen",
            systemImage: "checklist",
            description: Text("Hier werden deine Apple-Erinnerungen eingebunden.")
        )
        .navigationTitle("Erinnerungen")
    }
}
