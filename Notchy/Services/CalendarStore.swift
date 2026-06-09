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

struct CalendarSourceGroup: Identifiable, Equatable {
    let id: String
    let title: String
    let calendars: [SelectableCalendar]
}

struct SelectableCalendar: Identifiable, Equatable {
    let id: String
    let title: String
    let colorHex: String
}

@MainActor
final class CalendarStore: ObservableObject {
    @Published private(set) var events: [CalendarEvent] = []
    @Published private(set) var availableSources: [CalendarSourceGroup] = []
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
        case .fullAccess, .authorized:
            accessGranted = true
            reloadAvailableCalendars()
            fetchEvents()
        case .notDetermined:
            do {
                let granted = try await store.requestFullAccessToEvents()
                accessGranted = granted
                statusMessage = granted ? "" : "Kalenderåtkomst nekad"
                if granted {
                    reloadAvailableCalendars()
                    fetchEvents()
                }
            } catch {
                accessGranted = false
                statusMessage = "Kunde inte läsa kalender"
            }
        case .writeOnly:
            accessGranted = false
            statusMessage = "Läsrättigheter krävs — ge full kalenderåtkomst"
        default:
            accessGranted = false
            statusMessage = "Aktivera kalender i Systeminställningar"
        }
    }

    func reloadAvailableCalendars() {
        guard accessGranted else {
            availableSources = []
            return
        }

        let grouped = Dictionary(grouping: store.calendars(for: .event)) { calendar in
            calendar.source?.sourceIdentifier ?? calendar.calendarIdentifier
        }

        availableSources = grouped.values
            .compactMap { calendars -> CalendarSourceGroup? in
                guard let first = calendars.first, let source = first.source else { return nil }
                let sorted = calendars.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
                return CalendarSourceGroup(
                    id: source.sourceIdentifier,
                    title: sourceTitle(for: source),
                    calendars: sorted.map {
                        SelectableCalendar(
                            id: $0.calendarIdentifier,
                            title: $0.title,
                            colorHex: $0.cgColor?.hexString ?? "FF6B2C"
                        )
                    }
                )
            }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var nextEvent: CalendarEvent? { events.first }

    func refreshEvents() {
        fetchEvents()
    }

    private func sourceTitle(for source: EKSource) -> String {
        switch source.sourceType {
        case .calDAV where source.title.localizedCaseInsensitiveContains("google"):
            return "Google Kalender"
        case .calDAV:
            return source.title.isEmpty ? "CalDAV" : source.title
        case .local:
            return "På denna Mac"
        case .exchange:
            return "Exchange"
        case .mobileMe:
            return "iCloud"
        case .subscribed:
            return "Prenumerationer"
        case .birthdays:
            return "Födelsedagar"
        @unknown default:
            return source.title.isEmpty ? "Kalender" : source.title
        }
    }

    private func selectedCalendars() -> [EKCalendar]? {
        let selected = UserPreferences.shared.selectedCalendarIDs
        guard !selected.isEmpty else { return nil }

        let calendars = store.calendars(for: .event).filter { selected.contains($0.calendarIdentifier) }
        return calendars.isEmpty ? nil : calendars
    }

    private func fetchEvents() {
        guard accessGranted else { return }

        let now = Date()
        let end = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: selectedCalendars())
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

private extension CGColor {
    var hexString: String {
        guard let components = converted(to: CGColorSpaceCreateDeviceRGB(), intent: .defaultIntent, options: nil)?.components,
              components.count >= 3 else { return "FF6B2C" }
        let r = Int(components[0] * 255)
        let g = Int(components[1] * 255)
        let b = Int(components[2] * 255)
        return String(format: "%02X%02X%02X", r, g, b)
    }
}
