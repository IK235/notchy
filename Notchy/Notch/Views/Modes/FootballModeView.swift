import SwiftUI

struct FootballModeView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        let store = appState.footballStore

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Matcher")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                Button("Uppdatera") {
                    Task { await store.refresh() }
                }
                .font(.system(size: 10))
                .buttonStyle(.plain)
                .foregroundStyle(NotchyTheme.accent)
            }

            if !store.statusMessage.isEmpty && store.matches.isEmpty {
                Text(store.statusMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.45))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else if store.matches.isEmpty {
                Text("Inga matcher just nu")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 4) {
                    ForEach(store.matches.prefix(5)) { match in
                        FootballMatchRow(match: match)
                    }
                }
            }
        }
    }
}

struct FootballMatchRow: View {
    let match: FootballMatch

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(match.competitionName)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.35))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(match.homeTeam)
                        .lineLimit(1)
                    Text(match.scoreLine)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(match.isLive ? .green : NotchyTheme.primary)
                    Text(match.awayTeam)
                        .lineLimit(1)
                }
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.85))
            }

            Spacer(minLength: 4)

            Text(match.statusLabel)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(match.isLive ? .green : .white.opacity(0.4))
                .frame(minWidth: 28, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(match.isLive ? 0.08 : 0.05))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
