import Combine
import EventKit
import Foundation

struct CalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let startDate: Date
    let isAllDay: Bool

    var timeLabel: String {
        if isAllDay { return "Heldag" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: startDate)
    }

    var relativeLabel: String {
        let interval = startDate.timeIntervalSinceNow
        if interval < 0 { return "Pågår" }
        if interval < 3600 { return "Om \(Int(interval / 60)) min" }
        if interval < 86400 { return "Om \(Int(interval / 3600)) h" }
        return timeLabel
    }
}

@MainActor
final class CalendarStore: ObservableObject {
    @Published private(set) var events: [CalendarEvent] = []
    @Published private(set) var accessGranted = false
    @Published private(set) var statusMessage = "Laddar kalender…"

    private let store = EKEventStore()
    private var refreshTimer: Timer?

    func startMonitoring() {
        Task { await requestAccessIfNeeded() }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.fetchEvents()
            }
        }
    }

    func stopMonitoring() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func requestAccessIfNeeded() async {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .authorized, .fullAccess, .writeOnly:
            accessGranted = true
            fetchEvents()
        case .notDetermined:
            do {
                let granted = try await store.requestFullAccessToEvents()
                accessGranted = granted
                statusMessage = granted ? "" : "Kalenderåtkomst nekad"
                if granted { fetchEvents() }
            } catch {
                accessGranted = false
                statusMessage = "Kunde inte läsa kalender"
            }
        default:
            accessGranted = false
            statusMessage = "Aktivera kalender i Systeminställningar"
        }
    }

    var nextEvent: CalendarEvent? { events.first }

    private func fetchEvents() {
        guard accessGranted else { return }

        let now = Date()
        let end = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
        let ekEvents = store.events(matching: predicate)
            .filter { $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }
            .prefix(5)

        events = ekEvents.map {
            CalendarEvent(
                id: $0.eventIdentifier,
                title: $0.title ?? "Händelse",
                startDate: $0.startDate,
                isAllDay: $0.isAllDay
            )
        }
        statusMessage = events.isEmpty ? "Inga kommande händelser" : ""
    }
}
