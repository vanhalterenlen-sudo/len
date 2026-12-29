import Foundation
import EventKit

struct LenCalendarEvent: Identifiable {
    let id: String
    let title: String
    let date: Date
}

@MainActor
final class CalendarService: ObservableObject {
    @Published var events: [LenCalendarEvent] = []
    private let store = EKEventStore()

    func load() async {
        do {
            if #available(iOS 17.0, *) {
                let granted = try await store.requestFullAccessToEvents()
                guard granted else { return }
            } else {
                let granted = try await store.requestAccess(to: .event)
                guard granted else { return }
            }

            let start = Calendar.current.startOfDay(for: .now)
            let end = Calendar.current.date(byAdding: .day, value: 30, to: start)!
            let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)

            events = store.events(matching: predicate)
                .sorted { $0.startDate < $1.startDate }
                .map {
                    LenCalendarEvent(id: $0.eventIdentifier ?? UUID().uuidString,
                                     title: $0.title ?? "Termin",
                                     date: $0.startDate)
                }
        } catch {
            events = []
        }
    }
}
