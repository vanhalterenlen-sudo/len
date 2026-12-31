import Foundation
import EventKit
import Observation

struct LenCalendarEvent: Identifiable {
    let id: String
    let title: String
    let date: Date
}

@MainActor
@Observable
final class CalendarService {
    var events: [LenCalendarEvent] = []
    private let store = EKEventStore()

    func load() async {
        do {
            guard try await store.requestFullAccessToEvents() else { return }
            let today = Calendar.current.startOfDay(for: .now)
            let start = Calendar.current.date(byAdding: .year, value: -1, to: today)!
            let end = Calendar.current.date(byAdding: .year, value: 1, to: today)!
            let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)

            events = store.events(matching: predicate)
                .sorted { $0.startDate < $1.startDate }
                .map {
                    LenCalendarEvent(id: ($0.eventIdentifier ?? UUID().uuidString) + "-\($0.startDate.timeIntervalSince1970)",
                                     title: $0.title ?? "Termin",
                                     date: $0.startDate)
                }
        } catch {
            events = []
        }
    }
}
