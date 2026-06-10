import SwiftUI

struct FootballModeView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var preferences = UserPreferences.shared

    private var store: FootballStore { appState.footballStore }

    private var selectedCompetitions: [FootballCompetition] {
        FootballCompetition.catalog.filter { preferences.isFootballCompetitionSelected($0.code) }
    }

    private var activeCompetition: FootballCompetition? {
        if let code = store.focusedCompetitionCode {
            return selectedCompetitions.first { $0.code == code } ?? selectedCompetitions.first
        }
        return selectedCompetitions.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let detail = store.detail {
                detailContent(detail)
            } else {
                listContent
            }
        }
        .onAppear {
            ensureFocusedCompetition()
        }
        .onChange(of: store.contentTab) { _, newTab in
            loadTab(newTab, force: false)
        }
        .onChange(of: store.focusedCompetitionCode) { _, _ in
            loadTab(store.contentTab, force: false)
        }
        .onChange(of: preferences.selectedFootballCompetitions) { _, _ in
            ensureFocusedCompetition()
        }
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            if selectedCompetitions.isEmpty {
                noCompetitionsContent
            } else {
                header
                competitionPicker
                tabPicker
                tabContent
            }
        }
    }

    private var noCompetitionsContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Inga ligor valda")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
            Text("Välj ligor och VM under Inställningar → Lägen → Fotboll.")
                .font(.system(size: 10))
                .foregroundStyle(NotchyTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Öppna inställningar") {
                NotificationCenter.default.post(name: AppSettings.showSettingsNotification, object: nil)
            }
            .font(.system(size: 10, weight: .semibold))
            .buttonStyle(.plain)
            .foregroundStyle(NotchyTheme.accent)
        }
    }

    private var header: some View {
        HStack {
            Text(activeCompetition?.name ?? "Fotboll")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
            Spacer()
            Button {
                NotificationCenter.default.post(name: AppSettings.showSettingsNotification, object: nil)
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 10, weight: .semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(NotchyTheme.secondary)
            .help("Fotbollsinställningar")
            Button("Uppdatera") {
                Task {
                    switch store.contentTab {
                    case .matches:
                        await store.refresh()
                    case .standings:
                        if let code = activeCompetition?.code {
                            await store.loadStandings(for: code, force: true)
                        }
                    case .season:
                        if let code = activeCompetition?.code {
                            await store.loadSeasonMatches(for: code, force: true)
                        }
                    }
                }
            }
            .font(.system(size: 10))
            .buttonStyle(.plain)
            .foregroundStyle(NotchyTheme.accent)
        }
    }

    @ViewBuilder
    private var competitionPicker: some View {
        if selectedCompetitions.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(selectedCompetitions) { competition in
                        Button(competition.name) {
                            store.focusedCompetitionCode = competition.code
                        }
                        .font(.system(size: 9, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background {
                            Capsule().fill(
                                activeCompetition?.code == competition.code
                                    ? Color.white.opacity(0.16)
                                    : Color.white.opacity(0.06)
                            )
                        }
                        .foregroundStyle(
                            activeCompetition?.code == competition.code
                                ? NotchyTheme.primary
                                : NotchyTheme.secondary
                        )
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var tabPicker: some View {
        HStack(spacing: 2) {
            ForEach(FootballContentTab.allCases) { item in
                Button(item.title) {
                    store.contentTab = item
                }
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(store.contentTab == item ? Color.black : NotchyTheme.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background {
                    if store.contentTab == item {
                        Capsule().fill(Color.mint.opacity(0.9))
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(Color.white.opacity(0.06)))
    }

    @ViewBuilder
    private var tabContent: some View {
        switch store.contentTab {
        case .matches:
            matchesContent
        case .standings:
            standingsContent
        case .season:
            seasonContent
        }
    }

    @ViewBuilder
    private var matchesContent: some View {
        let code = activeCompetition?.code
        let live = store.liveMatches(for: code)
        let upcoming = store.upcomingMatches(for: code)
        let recent = store.recentResults(for: code)
        let hasAny = !live.isEmpty || !upcoming.isEmpty || !recent.isEmpty

        if !store.statusMessage.isEmpty && store.matches.isEmpty {
            emptyMessage(store.statusMessage)
        } else if !hasAny {
            emptyMessage("Inga matcher för \(activeCompetition?.name ?? "vald liga")")
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 8) {
                    if !live.isEmpty {
                        matchSection(title: "Live", matches: live)
                    }
                    if !upcoming.isEmpty {
                        matchSection(title: "Kommande", matches: Array(upcoming.prefix(8)))
                    }
                    if !recent.isEmpty {
                        matchSection(title: "Senaste resultat", matches: Array(recent.prefix(6)))
                    }
                }
            }
            .frame(maxHeight: 88)
        }
    }

    @ViewBuilder
    private var standingsContent: some View {
        if !store.secondaryStatusMessage.isEmpty && store.standingGroups.isEmpty {
            emptyMessage(store.secondaryStatusMessage)
        } else if store.standingGroups.isEmpty {
            emptyMessage("Hämtar tabell…")
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if store.hasGroupedStandings {
                    standingGroupPicker
                }
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 2) {
                        if let group = store.activeStandingGroup, !group.name.isEmpty {
                            Text(group.name)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.35))
                                .textCase(.uppercase)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 8)
                        }
                        standingsHeader
                        ForEach(store.standings) { row in
                            FootballStandingRowView(row: row) {
                                let ref = row.teamRef(
                                    competitionCode: activeCompetition?.code,
                                    provider: activeCompetition?.provider ?? .footballData
                                )
                                store.showTeam(ref, competitionCode: activeCompetition?.code)
                            }
                        }
                    }
                }
                .frame(maxHeight: store.hasGroupedStandings ? 112 : 88)
            }
        }
    }

    @ViewBuilder
    private var standingGroupPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(store.standingGroups) { group in
                    Button(group.name.isEmpty ? "Tabell" : group.name) {
                        store.selectStandingGroup(group.id)
                    }
                    .font(.system(size: 9, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background {
                        Capsule().fill(
                            store.focusedStandingGroupID == group.id
                                ? Color.white.opacity(0.16)
                                : Color.white.opacity(0.06)
                        )
                    }
                    .foregroundStyle(
                        store.focusedStandingGroupID == group.id
                            ? NotchyTheme.primary
                            : NotchyTheme.secondary
                    )
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var seasonContent: some View {
        if !store.secondaryStatusMessage.isEmpty && store.seasonMatches.isEmpty {
            emptyMessage(store.secondaryStatusMessage)
        } else if store.seasonMatches.isEmpty {
            emptyMessage("Hämtar säsong…")
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(store.seasonMatches.prefix(12)) { match in
                        matchRow(match)
                    }
                }
            }
            .frame(maxHeight: 88)
        }
    }

    @ViewBuilder
    private func detailContent(_ detail: FootballDetail) -> some View {
        switch detail {
        case .match(let match):
            FootballMatchDetailView(match: match, store: store, competitionCode: activeCompetition?.code)
        case .team(let ref):
            FootballTeamDetailView(ref: ref, store: store)
        case .teamMatches(let ref):
            FootballTeamMatchesView(ref: ref, store: store, competitionCode: activeCompetition?.code)
        }
    }

    private var standingsHeader: some View {
        HStack(spacing: 6) {
            Text("#")
                .frame(width: 14, alignment: .leading)
            Text("Lag")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("S")
                .frame(width: 16)
            Text("P")
                .frame(width: 18)
            Text("±")
                .frame(width: 22, alignment: .trailing)
        }
        .font(.system(size: 8, weight: .semibold))
        .foregroundStyle(.white.opacity(0.3))
        .padding(.horizontal, 8)
        .padding(.bottom, 2)
    }

    private func emptyMessage(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.45))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
    }

    private func matchSection(title: String, matches: [FootballMatch]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.35))
                .textCase(.uppercase)

            ForEach(matches) { match in
                matchRow(match)
            }
        }
    }

    private func matchRow(_ match: FootballMatch) -> some View {
        FootballMatchRow(
            match: match,
            isPinnedHeadline: store.isPinnedHeadline(match),
            onPin: { store.togglePinnedHeadlineMatch(match) },
            onSelect: { store.showMatch(match) },
            onHomeTeamTap: {
                if let ref = store.teamRef(from: match, home: true, competitionCode: activeCompetition?.code) {
                    store.showTeam(ref, competitionCode: activeCompetition?.code)
                }
            },
            onAwayTeamTap: {
                if let ref = store.teamRef(from: match, home: false, competitionCode: activeCompetition?.code) {
                    store.showTeam(ref, competitionCode: activeCompetition?.code)
                }
            }
        )
    }

    private func ensureFocusedCompetition() {
        guard !selectedCompetitions.isEmpty else { return }
        if let code = store.focusedCompetitionCode,
           selectedCompetitions.contains(where: { $0.code == code }) {
            return
        }
        store.focusedCompetitionCode = selectedCompetitions.first?.code
    }

    private func loadTab(_ tab: FootballContentTab, force: Bool) {
        guard let code = activeCompetition?.code else { return }
        Task {
            switch tab {
            case .matches:
                break
            case .standings:
                await store.loadStandings(for: code, force: force)
            case .season:
                await store.loadSeasonMatches(for: code, force: force)
            }
        }
    }
}

// MARK: - Back header

struct FootballDetailBackHeader: View {
    let title: String
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .bold))
                    Text("Tillbaka")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(NotchyTheme.accent)
            }
            .buttonStyle(.plain)

            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)

            Spacer()
        }
    }
}

// MARK: - Match detail

struct FootballMatchDetailView: View {
    let match: FootballMatch
    @ObservedObject var store: FootballStore
    let competitionCode: String?

    private var h2h: [FootballMatch] { store.headToHead(for: match) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FootballDetailBackHeader(title: "Match", onBack: store.popDetail)

            Button {
                store.togglePinnedHeadlineMatch(match)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: store.isPinnedHeadline(match) ? "star.fill" : "star")
                    Text(store.isPinnedHeadline(match) ? "Visas i notchen" : "Visa i notchen")
                }
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(store.isPinnedHeadline(match) ? .yellow : NotchyTheme.accent)
            }
            .buttonStyle(.plain)

            VStack(spacing: 10) {
                Text(match.competitionName)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.4))

                HStack(alignment: .center, spacing: 12) {
                    teamColumn(name: match.homeTeam, crest: match.homeCrestURL, home: true)
                    scoreColumn
                    teamColumn(name: match.awayTeam, crest: match.awayCrestURL, home: false)
                }

                HStack(spacing: 8) {
                    statusBadge
                    if let kickoff = match.kickoff {
                        Text(FootballFormatters.fullDate.string(from: kickoff))
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)

            if !h2h.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Senaste möten")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.35))
                        .textCase(.uppercase)
                    ForEach(h2h) { item in
                        Text("\(item.homeTeam) \(item.scoreLine) \(item.awayTeam)")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.6))
                            .lineLimit(1)
                    }
                }
            }
        }
    }

    private func teamColumn(name: String, crest: URL?, home: Bool) -> some View {
        Button {
            if let ref = store.teamRef(from: match, home: home, competitionCode: competitionCode) {
                store.showTeam(ref, competitionCode: competitionCode)
            }
        } label: {
            VStack(spacing: 4) {
                TeamCrestView(url: crest, size: 32)
                Text(name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var scoreColumn: some View {
        if let home = match.homeScore, let away = match.awayScore {
            VStack(spacing: 2) {
                Text("\(home)–\(away)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(match.isLive ? .green : NotchyTheme.primary)
                if let note = match.scoreNote {
                    Text(note)
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
        } else {
            Text("vs")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    private var statusBadge: some View {
        Text(match.isLive ? "LIVE" : match.statusLabel)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(match.isLive ? .green : .white.opacity(0.5))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.white.opacity(0.08))
            .clipShape(Capsule())
    }
}

// MARK: - Team detail

struct FootballTeamDetailView: View {
    let ref: FootballTeamRef
    @ObservedObject var store: FootballStore

    private var info: FootballTeamInfo? { store.teamInfo }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FootballDetailBackHeader(title: "Laginfo", onBack: store.popDetail)

            HStack(spacing: 10) {
                TeamCrestView(url: ref.crestURL, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(info?.fullName ?? ref.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(2)
                    if let standing = info?.standingRow ?? store.standingRow(for: ref) {
                        Text("#\(standing.position) · \(standing.points) p · \(standing.won)-\(standing.drawn)-\(standing.lost)")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                }
                Spacer()
            }

            if !store.teamInfoStatus.isEmpty {
                Text(store.teamInfoStatus)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))
            }

            VStack(alignment: .leading, spacing: 4) {
                if let founded = info?.founded {
                    infoRow("Grundat", "\(founded)")
                }
                if let venue = info?.venue {
                    infoRow("Arena", venue)
                }
                if let coach = info?.coach {
                    infoRow("Tränare", coach)
                }
                if let colors = info?.clubColors {
                    infoRow("Färger", colors)
                }
                if let website = info?.website {
                    Link(website.host ?? "Webbplats", destination: website)
                        .font(.system(size: 10))
                        .foregroundStyle(NotchyTheme.accent)
                }
            }

            Button {
                store.showTeamMatches(ref)
            } label: {
                HStack {
                    Image(systemName: "calendar")
                    Text("Visa lagets matcher")
                }
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color.mint.opacity(0.9))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.35))
                .frame(width: 52, alignment: .leading)
            Text(value)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(2)
        }
    }
}

// MARK: - Team matches

struct FootballTeamMatchesView: View {
    let ref: FootballTeamRef
    @ObservedObject var store: FootballStore
    let competitionCode: String?

    private var teamMatches: [FootballMatch] { store.matchesForTeam(ref) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FootballDetailBackHeader(title: ref.name, onBack: store.popDetail)

            if teamMatches.isEmpty {
                Text("Inga matcher hittades för laget")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(teamMatches.prefix(10)) { match in
                            FootballMatchRow(
                                match: match,
                                onSelect: { store.showMatch(match) },
                                onHomeTeamTap: {
                                    if let teamRef = store.teamRef(from: match, home: true, competitionCode: competitionCode) {
                                        store.showTeam(teamRef, competitionCode: competitionCode)
                                    }
                                },
                                onAwayTeamTap: {
                                    if let teamRef = store.teamRef(from: match, home: false, competitionCode: competitionCode) {
                                        store.showTeam(teamRef, competitionCode: competitionCode)
                                    }
                                }
                            )
                        }
                    }
                }
                .frame(maxHeight: 120)
            }
        }
    }
}

// MARK: - Rows

struct FootballStandingRowView: View {
    let row: FootballStandingRow
    var onSelect: (() -> Void)?

    var body: some View {
        Button(action: { onSelect?() }) {
            HStack(spacing: 6) {
                Text("\(row.position)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(row.position <= 3 ? .mint : .white.opacity(0.5))
                    .frame(width: 14, alignment: .leading)

                TeamCrestView(url: row.crestURL, size: 14)

                Text(row.teamName)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("\(row.played)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 16)

                Text("\(row.points)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(NotchyTheme.primary)
                    .frame(width: 18)

                Text(row.goalDifference >= 0 ? "+\(row.goalDifference)" : "\(row.goalDifference)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(width: 22, alignment: .trailing)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
    }
}

struct FootballMatchRow: View {
    let match: FootballMatch
    var isPinnedHeadline = false
    var onPin: (() -> Void)?
    var onSelect: (() -> Void)?
    var onHomeTeamTap: (() -> Void)?
    var onAwayTeamTap: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(match.competitionName)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.35))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Button(action: { onHomeTeamTap?() }) {
                        TeamCrestView(url: match.homeCrestURL, size: 14)
                    }
                    .buttonStyle(.plain)

                    Button(action: { onHomeTeamTap?() }) {
                        Text(match.homeTeam)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)

                    Button(action: { onSelect?() }) {
                        Text(match.scoreLine)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(match.isLive ? .green : NotchyTheme.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .buttonStyle(.plain)

                    Button(action: { onAwayTeamTap?() }) {
                        Text(match.awayTeam)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)

                    Button(action: { onAwayTeamTap?() }) {
                        TeamCrestView(url: match.awayCrestURL, size: 14)
                    }
                    .buttonStyle(.plain)
                }
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.85))
            }

            Spacer(minLength: 4)

            if let onPin {
                Button(action: onPin) {
                    Image(systemName: isPinnedHeadline ? "star.fill" : "star")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isPinnedHeadline ? .yellow : .white.opacity(0.25))
                }
                .buttonStyle(.plain)
                .help(isPinnedHeadline ? "Visas i notchen — klicka för automatisk" : "Visa i notchen")
            }

            Button(action: { onSelect?() }) {
                Text(match.statusLabel)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(match.isLive ? .green : .white.opacity(0.4))
                    .frame(minWidth: 28, alignment: .trailing)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(match.isLive ? 0.08 : isPinnedHeadline ? 0.07 : 0.05))
        .overlay {
            if isPinnedHeadline {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.yellow.opacity(0.35), lineWidth: 1)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

private enum FootballFormatters {
    static let fullDate: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        f.locale = Locale(identifier: "sv_SE")
        return f
    }()
}
