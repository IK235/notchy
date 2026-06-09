import SwiftUI

struct CalendarModeView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Kommande händelser")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                if !appState.calendarStore.accessGranted {
                    Button("Tillåt") {
                        Task { await appState.calendarStore.requestAccessIfNeeded() }
                    }
                    .font(.system(size: 10, weight: .medium))
                    .buttonStyle(.plain)
                    .foregroundStyle(.pink)
                }
            }

            if !appState.calendarStore.accessGranted {
                Text(appState.calendarStore.statusMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else if appState.calendarStore.events.isEmpty {
                Text(appState.calendarStore.statusMessage.isEmpty ? "Inga händelser idag" : appState.calendarStore.statusMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 4) {
                    ForEach(appState.calendarStore.events) { event in
                        HStack(spacing: 10) {
                            Text(event.timeLabel)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.pink)
                                .frame(width: 48, alignment: .leading)

                            Text(event.title)
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.85))
                                .lineLimit(1)

                            Spacer()

                            Text(event.relativeLabel)
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.35))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
        }
    }
}
