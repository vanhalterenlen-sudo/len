import SwiftUI
import EventKit
import MessageUI
import AppIntents

@main
struct MindApp: App {
    @State private var store = MindStore()

    var body: some Scene {
        WindowGroup {
            MindRootView()
                .environment(store)
        }
    }
}

struct MindRootView: View {
    @State private var tab = 0
    @AppStorage("mind.appearance") private var appearance = "system"

    private var preferredScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            ChecklistHome()
                .tabItem { Label("Checkliste", systemImage: "checkmark") }
                .tag(0)

            MindCalendarView()
                .tabItem { Label("Kalender", systemImage: "calendar") }
                .tag(1)

            TasksView()
                .tabItem { Label("Aufgaben", systemImage: "list.bullet") }
                .tag(2)

            MindSettingsView()
                .tabItem { Label("Einstellungen", systemImage: "gearshape") }
                .tag(3)
        }
        .tint(.primary)
        .tabViewStyle(.automatic)
        .preferredColorScheme(preferredScheme)
    }
}

// MARK: - 1. Checkliste

struct ChecklistHome: View {
    @Environment(MindStore.self) private var store
    @State private var selectedRoutine: MindRoutine?
    @State private var showTask = false
    @State private var showCategory = false
    @State private var showRoutine = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Mind")
                                .font(.largeTitle.bold())
                            Text("Dein Tag")
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        StreakBadge(streak: store.currentStreak)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Routinen")
                                .font(.title2.bold())
                            Spacer()
                            Button { showRoutine = true } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title3)
                            }
                            .buttonStyle(.plain)
                        }

                        if store.routines.isEmpty {
                            Button { showRoutine = true } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "plus")
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("Eigene Routine hinzufügen")
                                            .font(.headline)
                                        Text("Zum Beispiel morgens, beim Sport oder abends.")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(.secondary)
                                }
                                .padding()
                                .foregroundStyle(.primary)
                                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                            }
                            .buttonStyle(.plain)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                ForEach(store.routines) { routine in
                                    RoutineCard(routine: routine) { selectedRoutine = routine }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Tagescheckliste")
                                .font(.title2.bold())
                            Spacer()
                            Text("\(store.tasks.filter { $0.dueDate.map { Calendar.current.isDateInToday($0) } ?? true }.filter { !$0.isDone }.count) offen")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        let todayTasks = store.tasks.filter {
                            $0.dueDate.map { Calendar.current.isDateInToday($0) } ?? true
                        }

                        if todayTasks.isEmpty {
                            Text("Noch keine Aufgaben für heute.")
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                        } else {
                            VStack(spacing: 0) {
                                ForEach(todayTasks) { task in
                                    Button { store.toggleTask(task) } label: {
                                        HStack(spacing: 12) {
                                            Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                                            Text(task.title)
                                                .strikethrough(task.isDone)
                                            Spacer()
                                            if let category = store.categories.first(where: { $0.id == task.categoryID }) {
                                                Text(category.name)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .padding(.vertical, 12)
                                        .foregroundStyle(.primary)
                                    }
                                    .buttonStyle(.plain)
                                    if task.id != todayTasks.last?.id {
                                        Divider()
                                    }
                                }
                            }
                            .padding(.horizontal)
                            .glassEffect(.regular, in: .rect(cornerRadius: 18))
                        }
                    }
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Aufgabe hinzufügen") { showTask = true }
                        Button("Kategorie hinzufügen") { showCategory = true }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showTask) { NewMindTaskView() }
            .sheet(isPresented: $showCategory) { NewCategoryView() }
            .sheet(isPresented: $showRoutine) { NewRoutineView() }
            .sheet(item: $selectedRoutine) { routine in
                RoutineDetailView(routine: routine)
            }
        }
    }
}

struct RoutineCard: View {
    @Environment(MindStore.self) private var store
    let routine: MindRoutine
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: store.isRoutineDoneToday(routine) ? "checkmark.circle.fill" : "arrow.clockwise.circle")
                    .font(.title2)
                Text(routine.name)
                    .font(.headline)
                    .lineLimit(2)
                Text("\(routine.steps.count) Schritte")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 125, alignment: .leading)
            .padding(14)
            .foregroundStyle(.primary)
            .glassEffect(.regular, in: .rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }
}

struct RoutineDetailView: View {
    @Environment(MindStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let routine: MindRoutine

    var body: some View {
        NavigationStack {
            List {
                Section(routine.name) {
                    ForEach(routine.steps, id: \.self) { step in
                        Label(step, systemImage: "circle")
                    }
                }

                Section {
                    Button {
                        store.completeRoutine(routine)
                    } label: {
                        Label(
                            store.isRoutineDoneToday(routine) ? "Heute erledigt" : "Routine für heute abschließen",
                            systemImage: store.isRoutineDoneToday(routine) ? "checkmark.circle.fill" : "checkmark.circle"
                        )
                    }
                }
            }
            .navigationTitle(routine.name)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(role: .destructive) {
                            store.deleteRoutine(routine)
                            dismiss()
                        } label: {
                            Label("Routine löschen", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}

struct NewRoutineView: View {
    @Environment(MindStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var stepsText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Routine") {
                    TextField("Name der Routine", text: $name)
                    Text("Der Name ist frei wählbar – z. B. „Morgens um 6“, „Vor dem Training“ oder „Abends“.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Schritte") {
                    TextField("Ein Schritt pro Zeile", text: $stepsText, axis: .vertical)
                        .lineLimit(3...10)
                }
            }
            .navigationTitle("Neue Routine")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hinzufügen") {
                        store.addRoutine(name: name, steps: stepsText.components(separatedBy: .newlines))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct ChecklistCategory: View {
    @Environment(MindStore.self) private var store
    let category: MindCategory

    var body: some View {
        let items = store.tasks.filter { $0.categoryID == category.id }

        VStack(alignment: .leading, spacing: 10) {
            Text(category.name)
                .font(.title3.bold())

            if items.isEmpty {
                Text("Keine Aufgaben")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(items) { task in
                    Button { store.toggleTask(task) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                            Text(task.title)
                                .strikethrough(task.isDone)
                            Spacer()
                        }
                        .padding(.vertical, 4)
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}

struct StreakBadge: View {
    let streak: Int

    var body: some View {
        VStack(spacing: 2) {
            Text("🔥 \(streak)")
                .font(.headline)
            Text("Tage")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.background)
        .clipShape(Capsule())
        .overlay { Capsule().stroke(.primary.opacity(0.08)) }
    }
}

// MARK: - 2. Kalender

struct MindCalendarView: View {
    @State private var service = CalendarService()
    @State private var month = Date()
    @State private var selectedDate: Date?
    @Environment(MindStore.self) private var store

    private var monthDays: [Date] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let firstWeek = calendar.dateInterval(of: .weekOfYear, for: interval.start),
              let lastWeek = calendar.dateInterval(of: .weekOfYear, for: interval.end.addingTimeInterval(-1)) else { return [] }
        var dates: [Date] = []
        var date = firstWeek.start
        while date < lastWeek.end {
            dates.append(date)
            date = calendar.date(byAdding: .day, value: 1, to: date)!
        }
        return dates
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Button { changeMonth(-1) } label: { Image(systemName: "chevron.left") }
                        Spacer()
                        Text(month.formatted(.dateTime.month(.wide).year()))
                            .font(.title2.bold())
                        Spacer()
                        Button { changeMonth(1) } label: { Image(systemName: "chevron.right") }
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 10) {
                        ForEach(["Mo","Di","Mi","Do","Fr","Sa","So"], id: \.self) {
                            Text($0).font(.caption.bold()).foregroundStyle(.secondary)
                        }

                        ForEach(monthDays, id: \.self) { date in
                            let hasEvent = service.events.contains { Calendar.current.isDate($0.date, inSameDayAs: date) }
                            let isSelected = selectedDate.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false

                            Button {
                                selectedDate = date
                            } label: {
                                VStack(spacing: 3) {
                                    Text(date.formatted(.dateTime.day()))
                                        .frame(maxWidth: .infinity, minHeight: 34)
                                        .background(isSelected ? Color.primary : .clear)
                                        .foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : .primary)
                                        .clipShape(Circle())
                                    Circle()
                                        .fill(hasEvent ? Color.red : .clear)
                                        .frame(width: 5, height: 5)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if let selectedDate {
                        let events = service.events.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
                        VStack(alignment: .leading, spacing: 10) {
                            Text(selectedDate.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                                .font(.title3.bold())
                            if events.isEmpty {
                                Text("Kein Termin an diesem Tag.")
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(events) { event in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(event.title).font(.headline)
                                        Text(event.date.formatted(date: .omitted, time: .shortened))
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding()
                                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
                                }
                            }
                        }
                    }

                    if !monthCountdowns.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Countdowns dieses Monats")
                                .font(.title3.bold())
                            ForEach(monthCountdowns) { countdown in
                                HStack {
                                    Image(systemName: "timer")
                                    VStack(alignment: .leading) {
                                        Text(countdown.title)
                                        Text(countdown.targetDate.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(countdown.remainingText)
                                        .font(.caption.monospacedDigit())
                                }
                                .padding()
                                .glassEffect(.regular, in: .rect(cornerRadius: 16))
                            }
                        }
                    }

                    if !store.goals.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Goals")
                                .font(.title3.bold())
                            ForEach(store.goals) { goal in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(goal.title)
                                        Spacer()
                                        Text("\(Int(goal.progress * 100))%")
                                            .foregroundStyle(.secondary)
                                    }
                                    ProgressView(value: goal.progress)
                                }
                                .padding()
                                .background(.background)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Kalender")
            .task { await service.load() }
        }
    }

    private var monthCountdowns: [MindCountdown] {
        store.countdowns.filter {
            Calendar.current.isDate($0.targetDate, equalTo: month, toGranularity: .month)
        }.sorted { $0.targetDate < $1.targetDate }
    }

    private func changeMonth(_ value: Int) {
        month = Calendar.current.date(byAdding: .month, value: value, to: month) ?? month
    }
}

// MARK: - 3. Aufgaben

struct TasksView: View {
    @Environment(MindStore.self) private var store
    @State private var showTask = false
    @State private var messageTask: MindTask?

    var body: some View {
        NavigationStack {
            List {
                Section("Checklisten-Kategorien") {
                    ForEach(store.categories) { category in
                        NavigationLink(category.name) {
                            CategoryTasksView(category: category)
                        }
                    }
                }

                Section("Routinen") {
                    ForEach(store.routines) { routine in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(routine.name)
                                Text("\(routine.steps.count) Schritte")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                store.completeRoutine(routine)
                            } label: {
                                Image(systemName: store.isRoutineDoneToday(routine) ? "checkmark.circle.fill" : "circle")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                Section("iMessage & Kurzbefehle") {
                    Label("Aufgaben per iMessage übernehmen", systemImage: "message.badge.filled.fill")
                    Text("Mind kann iMessage-Nachrichten nicht selbst lesen. Du kannst aber in Kurzbefehle eine persönliche Automation für Nachrichten deiner Mutter einrichten. Der Nachrichtentext wird dann an „Aufgabe zu Mind hinzufügen“ übergeben.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Kurzbefehle") {
                    Label("Aufgabe zu Mind hinzufügen", systemImage: "plus.circle")
                    Text("Damit kannst du z. B. aus einer Nachricht direkt eine neue Mind-Aufgabe erstellen.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Aufgaben teilen") {
                    ForEach(store.tasks) { task in
                        Button {
                            messageTask = task
                        } label: {
                            Label(task.title, systemImage: "message")
                        }
                    }
                }
            }
            .navigationTitle("Aufgaben")
            .toolbar {
                Button { showTask = true } label: { Image(systemName: "plus") }
            }
            .sheet(isPresented: $showTask) { NewMindTaskView() }
            .sheet(item: $messageTask) { task in
                MessageComposer(body: "Neue Mind-Aufgabe: \(task.title)")
            }
        }
    }
}

struct CategoryTasksView: View {
    @Environment(MindStore.self) private var store
    let category: MindCategory

    var body: some View {
        List {
            ForEach(store.tasks.filter { $0.categoryID == category.id }) { task in
                Button { store.toggleTask(task) } label: {
                    Label(task.title, systemImage: task.isDone ? "checkmark.circle.fill" : "circle")
                }
                .foregroundStyle(.primary)
            }
        }
        .navigationTitle(category.name)
    }
}

struct NewMindTaskView: View {
    @Environment(MindStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var categoryID: UUID?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Aufgabe", text: $title)
                Picker("Kategorie", selection: $categoryID) {
                    Text("Kategorie wählen").tag(Optional<UUID>.none)
                    ForEach(store.categories) { category in
                        Text(category.name).tag(Optional(category.id))
                    }
                }
            }
            .onAppear { categoryID = categoryID ?? store.categories.first?.id }
            .navigationTitle("Neue Aufgabe")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hinzufügen") {
                        if let categoryID { store.addTask(title: title, categoryID: categoryID) }
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || categoryID == nil)
                }
            }
        }
    }
}

struct NewCategoryView: View {
    @Environment(MindStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form { TextField("Name", text: $name) }
                .navigationTitle("Neue Kategorie")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Hinzufügen") {
                            store.addCategory(name: name)
                            dismiss()
                        }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }
    }
}

// MARK: - 4. Einstellungen

struct MindSettingsView: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    AccountView()
                } label: {
                    SettingsRow(title: "Account", systemImage: "person.crop.circle")
                }

                NavigationLink {
                    MindSettingsDetailView()
                } label: {
                    SettingsRow(title: "Mind", systemImage: "brain.head.profile")
                }

                NavigationLink {
                    AppSettingsView()
                } label: {
                    SettingsRow(title: "App", systemImage: "app")
                }

                NavigationLink {
                    AboutMindView()
                } label: {
                    SettingsRow(title: "Über Mind", systemImage: "info.circle")
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Einstellungen")
        }
    }
}

struct SettingsRow: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 24)
                .foregroundStyle(.primary)

            Text(title)
                .font(.body)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

struct AccountView: View {
    @AppStorage("mind.account.name") private var name = ""

    var body: some View {
        Form {
            Section("Account") {
                TextField("Name", text: $name)
            }

            Section {
                HStack {
                    Label("Synchronisierung", systemImage: "arrow.triangle.2.circlepath")
                    Spacer()
                    Text("Bereit")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Account")
    }
}

struct MindSettingsDetailView: View {
    @AppStorage("mind.streak.enabled") private var streakEnabled = true
    @AppStorage("mind.startOfWeek") private var startOfWeek = 2

    var body: some View {
        Form {
            Section("Streak") {
                Toggle("Streak aktiv", isOn: $streakEnabled)
                Text("Mind zählt eine tägliche Aktivität als Fortschritt für deinen Streak.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Kalender") {
                Picker("Wochenbeginn", selection: $startOfWeek) {
                    Text("Montag").tag(2)
                    Text("Sonntag").tag(1)
                }
            }
        }
        .navigationTitle("Mind")
    }
}

struct AppSettingsView: View {
    @AppStorage("mind.appearance") private var appearance = "system"
    @AppStorage("mind.notifications") private var notifications = true

    var body: some View {
        Form {
            Section("Erscheinungsbild") {
                Picker("Modus", selection: $appearance) {
                    Text("System").tag("system")
                    Text("Hell").tag("light")
                    Text("Dunkel").tag("dark")
                }
            }

            Section("Benachrichtigungen") {
                Toggle("Benachrichtigungen", isOn: $notifications)
            }
        }
        .navigationTitle("App")
    }
}

struct AboutMindView: View {
    var body: some View {
        Form {
            Section("Mind") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text("1.0")
                        .foregroundStyle(.secondary)
                }
                Text("Mind hilft dir dabei, deinen Tag, Routinen, Aufgaben, Ziele und Termine übersichtlich zu organisieren.")
                    .foregroundStyle(.secondary)
            }

            Section {
                Link(destination: URL(string: "https://github.com/vanhalterenlen-sudo/len")!) {
                    Label("Mind auf GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
            }
        }
        .navigationTitle("Über Mind")
    }
}

// MARK: - Mail / Messages

struct MessageComposer: UIViewControllerRepresentable {
    let body: String

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            controller.dismiss(animated: true)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.messageComposeDelegate = context.coordinator
        controller.body = body
        return controller
    }

    func updateUIViewController(_ controller: MFMessageComposeViewController, context: Context) {}
}
