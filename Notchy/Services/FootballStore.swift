import Combine
import Foundation

enum FootballProvider: String, Codable {
    case footballData
    case apiSports
}

struct FootballCompetition: Identifiable, Codable, Equatable, Hashable {
    let code: String
    let name: String
    let category: String
    let provider: FootballProvider
    /// api-football.com league ID (t.ex. 113 = Allsvenskan).
    let apiSportsLeagueID: Int?

    var id: String { code }

    static let catalog: [FootballCompetition] = [
        FootballCompetition(code: "PL", name: "Premier League", category: "Ligor", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "PD", name: "La Liga", category: "Ligor", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "SA", name: "Serie A", category: "Ligor", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "BL1", name: "Bundesliga", category: "Ligor", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "FL1", name: "Ligue 1", category: "Ligor", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "DED", name: "Eredivisie", category: "Ligor", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "PPL", name: "Primeira Liga", category: "Ligor", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "TSL", name: "Süper Lig", category: "Ligor", provider: .apiSports, apiSportsLeagueID: 203),
        FootballCompetition(code: "ALLSV", name: "Allsvenskan", category: "Ligor", provider: .apiSports, apiSportsLeagueID: 113),
        FootballCompetition(code: "CL", name: "Champions League", category: "Turneringar", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "EL", name: "Europa League", category: "Turneringar", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "EC", name: "EM", category: "Landslag", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "WC", name: "VM", category: "Landslag", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "CLI", name: "Copa Libertadores", category: "Turneringar", provider: .footballData, apiSportsLeagueID: nil),
        FootballCompetition(code: "WCQ_UEFA", name: "VM-kval UEFA", category: "Landslag", provider: .footballData, apiSportsLeagueID: nil),
    ]

    static func byCode(_ code: String) -> FootballCompetition? {
        catalog.first { $0.code == code }
    }
}

struct FootballMatch: Identifiable, Equatable {
    let id: Int
    let homeTeamID: Int?
    let awayTeamID: Int?
    let homeTeam: String
    let awayTeam: String
    let homeCrestURL: URL?
    let awayCrestURL: URL?
    let homeScore: Int?
    let awayScore: Int?
    /// T.ex. "(4–3 str)" eller "(4–3 e.f.)"
    let scoreNote: String?
    let status: FootballMatchStatus
    let competitionCode: String
    let competitionName: String
    let minute: Int?
    let kickoff: Date?

    var isLive: Bool { status.isLive }
    var isFinished: Bool { status.isFinished }
    var isScheduled: Bool { status.isScheduled }

    var scoreLine: String {
        if let homeScore, let awayScore {
            if let scoreNote {
                return "\(homeScore)–\(awayScore) \(scoreNote)"
            }
            return "\(homeScore)–\(awayScore)"
        }
        return "vs"
    }

    var collapsedLine: String {
        "\(homeTeam) \(scoreLine) \(awayTeam)"
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d/M"
        f.locale = Locale(identifier: "sv_SE")
        return f
    }()

    var statusLabel: String {
        switch status {
        case .scheduled:
            guard let kickoff else { return "Kommande" }
            if Calendar.current.isDateInToday(kickoff) || Calendar.current.isDateInTomorrow(kickoff) {
                return Self.timeFormatter.string(from: kickoff)
            }
            return Self.shortDateFormatter.string(from: kickoff)
        case .live(let min):
            return min.map { "\($0)'" } ?? "LIVE"
        case .halftime:
            return "HT"
        case .finished:
            if scoreNote?.contains("str") == true { return "str" }
            if scoreNote?.contains("e.f.") == true { return "e.f." }
            guard let kickoff else { return "FT" }
            if Calendar.current.isDateInToday(kickoff) { return "FT" }
            if Calendar.current.isDateInYesterday(kickoff) { return "Igår" }
            return Self.shortDateFormatter.string(from: kickoff)
        case .postponed:
            return "Flyttad"
        case .cancelled:
            return "Avbruten"
        }
    }
}

enum FootballMatchStatus: Equatable {
    case scheduled
    case live(minute: Int?)
    case halftime
    case finished
    case postponed
    case cancelled

    var isLive: Bool {
        switch self {
        case .live, .halftime: true
        default: false
        }
    }

    var isFinished: Bool {
        if case .finished = self { return true }
        return false
    }

    var isScheduled: Bool {
        if case .scheduled = self { return true }
        return false
    }

    static func from(apiStatus: String, minute: Int?, duration: String? = nil) -> FootballMatchStatus {
        switch apiStatus.uppercased() {
        case "IN_PLAY", "LIVE":
            return .live(minute: minute)
        case "PAUSED":
            return .halftime
        case "FINISHED":
            if duration == "PENALTY_SHOOTOUT" { return .finished }
            return .finished
        case "POSTPONED":
            return .postponed
        case "CANCELLED", "SUSPENDED":
            return .cancelled
        default:
            return .scheduled
        }
    }
}

enum FootballAPIError: Error {
    case invalidURL
    case invalidResponse
    case unauthorized
    case rateLimited
    case http(Int)
}

@MainActor
final class FootballStore: ObservableObject {
    private static let resultsLookbackDays = 3
    private static let upcomingLookaheadDays = 45
    private static let standingsCacheTTL: TimeInterval = 3_600
    private static let seasonCacheTTL: TimeInterval = 21_600

    @Published var contentTab: FootballContentTab {
        didSet { UserDefaults.standard.set(contentTab.rawValue, forKey: Keys.contentTab) }
    }
    @Published var focusedCompetitionCode: String? {
        didSet { UserDefaults.standard.set(focusedCompetitionCode, forKey: Keys.focusedCompetition) }
    }
    @Published var pinnedHeadlineMatchID: Int? {
        didSet {
            if let pinnedHeadlineMatchID {
                UserDefaults.standard.set(pinnedHeadlineMatchID, forKey: Keys.pinnedHeadlineMatch)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.pinnedHeadlineMatch)
            }
        }
    }

    @Published private(set) var matches: [FootballMatch] = []
    @Published private(set) var standings: [FootballStandingRow] = []
    @Published private(set) var standingGroups: [FootballStandingGroup] = []
    @Published var focusedStandingGroupID: String?
    @Published private(set) var seasonMatches: [FootballMatch] = []
    @Published private(set) var statusMessage = "Hämtar matcher…"
    @Published private(set) var secondaryStatusMessage = ""
    @Published var detail: FootballDetail?
    @Published private(set) var teamInfo: FootballTeamInfo?
    @Published private(set) var teamInfoStatus = ""

    private enum Keys {
        static let contentTab = "notchy.football.tab"
        static let focusedCompetition = "notchy.football.focusedCompetition"
        static let pinnedHeadlineMatch = "notchy.football.pinnedHeadlineMatch"
    }

    var liveMatches: [FootballMatch] { matches.filter(\.isLive) }
    var upcomingMatches: [FootballMatch] { matches.filter(\.isScheduled) }
    var recentResults: [FootballMatch] { matches.filter(\.isFinished) }
    var hasGroupedStandings: Bool { standingGroups.count > 1 }
    var isShowingDetail: Bool { detail != nil }

    var activeStandingGroup: FootballStandingGroup? {
        if let focusedStandingGroupID,
           let group = standingGroups.first(where: { $0.id == focusedStandingGroupID }) {
            return group
        }
        return standingGroups.first
    }

    func matches(for competitionCode: String?) -> [FootballMatch] {
        guard let competitionCode else { return matches }
        return matches.filter { $0.competitionCode == competitionCode }
    }

    func liveMatches(for competitionCode: String?) -> [FootballMatch] {
        matches(for: competitionCode).filter(\.isLive)
    }

    func upcomingMatches(for competitionCode: String?) -> [FootballMatch] {
        matches(for: competitionCode).filter(\.isScheduled)
    }

    func recentResults(for competitionCode: String?) -> [FootballMatch] {
        matches(for: competitionCode).filter(\.isFinished)
    }

    private struct CachedStandings {
        let fetchedAt: Date
        let groups: [FootballStandingGroup]
    }

    private struct CachedSeason {
        let fetchedAt: Date
        let matches: [FootballMatch]
    }

    private var standingsCache: [String: CachedStandings] = [:]
    private var seasonCache: [String: CachedSeason] = [:]
    private var competitionSeasonCache: [String: Int] = [:]
    private var teamInfoCache: [String: CachedTeamInfo] = [:]

    private struct CachedTeamInfo {
        let fetchedAt: Date
        let info: FootballTeamInfo
    }

    private static let teamInfoCacheTTL: TimeInterval = 86_400

    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoFormatterFallback = ISO8601DateFormatter()

    private var refreshTimer: Timer?
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
        if let raw = UserDefaults.standard.string(forKey: Keys.contentTab),
           let tab = FootballContentTab(rawValue: raw) {
            contentTab = tab
        } else {
            contentTab = .matches
        }
        focusedCompetitionCode = UserDefaults.standard.string(forKey: Keys.focusedCompetition)
        let storedPin = UserDefaults.standard.object(forKey: Keys.pinnedHeadlineMatch) as? Int
        pinnedHeadlineMatchID = storedPin
    }

    func isPinnedHeadline(_ match: FootballMatch) -> Bool {
        pinnedHeadlineMatchID == match.id
    }

    func togglePinnedHeadlineMatch(_ match: FootballMatch) {
        pinnedHeadlineMatchID = pinnedHeadlineMatchID == match.id ? nil : match.id
    }

    var headlineMatch: FootballMatch? {
        headlineMatch(for: focusedCompetitionCode)
    }

    func headlineMatch(for competitionCode: String?) -> FootballMatch? {
        if let pinnedID = pinnedHeadlineMatchID,
           let pinned = matches.first(where: { $0.id == pinnedID }) {
            return pinned
        }

        let pool = matches(for: competitionCode)
        if let live = pool.first(where: \.isLive) { return live }
        if let next = pool.first(where: \.isScheduled) { return next }
        return pool.first
    }

    func startMonitoring() {
        Task { await refresh() }
        scheduleTimer()
    }

    func stopMonitoring() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func showMatch(_ match: FootballMatch) {
        detail = .match(match)
    }

    func showTeam(_ ref: FootballTeamRef, competitionCode: String?) {
        var teamRef = ref
        if teamRef.competitionCode == nil {
            teamRef = FootballTeamRef(
                id: ref.id,
                name: ref.name,
                crestURL: ref.crestURL,
                competitionCode: competitionCode,
                provider: ref.provider
            )
        }
        detail = .team(teamRef)
        Task { await loadTeamInfo(for: teamRef) }
    }

    func showTeamMatches(_ ref: FootballTeamRef) {
        detail = .teamMatches(ref)
    }

    func popDetail() {
        switch detail {
        case .teamMatches(let ref):
            detail = .team(ref)
        default:
            detail = nil
            teamInfo = nil
            teamInfoStatus = ""
        }
    }

    func matchesForTeam(_ ref: FootballTeamRef) -> [FootballMatch] {
        var pool = matches
        if let code = ref.competitionCode ?? focusedCompetitionCode {
            pool += seasonCache[code]?.matches ?? []
        } else {
            pool += seasonMatches
        }
        var seen = Set<Int>()
        return pool.filter { match in
            guard matchesTeam(match, ref: ref) else { return false }
            return seen.insert(match.id).inserted
        }
        .sorted { ($0.kickoff ?? .distantPast) > ($1.kickoff ?? .distantPast) }
    }

    func headToHead(for match: FootballMatch, limit: Int = 3) -> [FootballMatch] {
        let pool = seasonMatches + matches.filter(\.isFinished)
        var seen = Set<Int>()
        return pool.filter { item in
            guard item.id != match.id else { return false }
            let samePair =
                (item.homeTeamID == match.homeTeamID && item.awayTeamID == match.awayTeamID)
                || (item.homeTeamID == match.awayTeamID && item.awayTeamID == match.homeTeamID)
                || (item.homeTeam == match.homeTeam && item.awayTeam == match.awayTeam)
                || (item.homeTeam == match.awayTeam && item.awayTeam == match.homeTeam)
            guard samePair, seen.insert(item.id).inserted else { return false }
            return true
        }
        .sorted { ($0.kickoff ?? .distantPast) > ($1.kickoff ?? .distantPast) }
        .prefix(limit)
        .map { $0 }
    }

    func standingRow(for ref: FootballTeamRef) -> FootballStandingRow? {
        standings.first { $0.id == ref.id || $0.teamName == ref.name }
    }

    func teamRef(from match: FootballMatch, home: Bool, competitionCode: String?) -> FootballTeamRef? {
        let id = home ? match.homeTeamID : match.awayTeamID
        let name = home ? match.homeTeam : match.awayTeam
        let crest = home ? match.homeCrestURL : match.awayCrestURL
        guard id != nil || !name.isEmpty else { return nil }
        let provider = FootballCompetition.byCode(competitionCode ?? match.competitionCode)?.provider ?? .footballData
        return FootballTeamRef(
            id: id ?? name.hashValue,
            name: name,
            crestURL: crest,
            competitionCode: competitionCode ?? match.competitionCode,
            provider: provider
        )
    }

    func loadTeamInfo(for ref: FootballTeamRef, force: Bool = false) async {
        let cacheKey = "\(ref.provider.rawValue)-\(ref.id)"
        if !force,
           let cached = teamInfoCache[cacheKey],
           Date().timeIntervalSince(cached.fetchedAt) < Self.teamInfoCacheTTL {
            teamInfo = cached.info
            teamInfoStatus = ""
            return
        }

        teamInfoStatus = "Hämtar laginfo…"
        let standing = standingRow(for: ref)

        do {
            let info: FootballTeamInfo
            switch ref.provider {
            case .footballData:
                info = try await fetchFootballDataTeamInfo(ref: ref, standing: standing)
            case .apiSports:
                info = try await APISportsFootballClient.fetchTeamInfo(
                    teamID: ref.id,
                    apiKey: FootballSecrets.apiFootballKey,
                    session: session,
                    ref: ref,
                    standing: standing
                )
            }
            teamInfoCache[cacheKey] = CachedTeamInfo(fetchedAt: Date(), info: info)
            teamInfo = info
            teamInfoStatus = ""
        } catch {
            teamInfo = FootballTeamInfo(
                ref: ref,
                fullName: ref.name,
                founded: nil,
                venue: nil,
                coach: nil,
                website: nil,
                clubColors: nil,
                standingRow: standing
            )
            teamInfoStatus = standing == nil ? "Begränsad laginfo" : ""
        }
    }

    private func matchesTeam(_ match: FootballMatch, ref: FootballTeamRef) -> Bool {
        if let homeID = match.homeTeamID, homeID == ref.id { return true }
        if let awayID = match.awayTeamID, awayID == ref.id { return true }
        return match.homeTeam == ref.name || match.awayTeam == ref.name
    }

    func loadStandings(for code: String, force: Bool = false) async {
        if !force,
           let cached = standingsCache[code],
           Date().timeIntervalSince(cached.fetchedAt) < Self.standingsCacheTTL {
            applyStandingGroups(cached.groups)
            secondaryStatusMessage = cached.groups.isEmpty ? "Ingen tabell tillgänglig" : ""
            return
        }

        guard let competition = FootballCompetition.byCode(code) else {
            applyStandingGroups([])
            secondaryStatusMessage = "Okänd liga"
            return
        }

        guard hasAPIKey(for: competition.provider) else {
            applyStandingGroups([])
            secondaryStatusMessage = "Ingen tabell tillgänglig just nu"
            return
        }

        do {
            let groups = try await fetchStandings(for: competition)
            let enriched = Self.enrichStandingGroups(groups)
            standingsCache[code] = CachedStandings(fetchedAt: Date(), groups: enriched)
            applyStandingGroups(enriched)
            secondaryStatusMessage = enriched.isEmpty ? "Ingen tabell tillgänglig" : ""
        } catch FootballAPIError.unauthorized {
            applyStandingGroups([])
            secondaryStatusMessage = "Kunde inte hämta tabell just nu"
        } catch FootballAPIError.rateLimited {
            secondaryStatusMessage = "API-gräns nådd — försök igen senare"
        } catch {
            applyStandingGroups([])
            secondaryStatusMessage = "Kunde inte hämta tabell"
        }
    }

    private func applyStandingGroups(_ groups: [FootballStandingGroup]) {
        standingGroups = groups
        standings = activeStandingGroup?.rows ?? []
        if let focusedStandingGroupID,
           groups.contains(where: { $0.id == focusedStandingGroupID }) {
            standings = groups.first(where: { $0.id == focusedStandingGroupID })?.rows ?? standings
            return
        }
        focusedStandingGroupID = groups.first?.id
        standings = groups.first?.rows ?? []
    }

    func selectStandingGroup(_ id: String) {
        guard standingGroups.contains(where: { $0.id == id }) else { return }
        focusedStandingGroupID = id
        standings = standingGroups.first(where: { $0.id == id })?.rows ?? []
    }

    func loadSeasonMatches(for code: String, force: Bool = false) async {
        if !force,
           let cached = seasonCache[code],
           Date().timeIntervalSince(cached.fetchedAt) < Self.seasonCacheTTL {
            seasonMatches = cached.matches
            secondaryStatusMessage = cached.matches.isEmpty ? "Inga spelade matcher än" : ""
            return
        }

        guard let competition = FootballCompetition.byCode(code) else {
            seasonMatches = []
            secondaryStatusMessage = "Okänd liga"
            return
        }

        guard hasAPIKey(for: competition.provider) else {
            seasonMatches = []
            secondaryStatusMessage = "Ingen säsongsdata tillgänglig just nu"
            return
        }

        do {
            let results = try await fetchSeasonMatches(for: competition)
            seasonCache[code] = CachedSeason(fetchedAt: Date(), matches: results)
            seasonMatches = results
            secondaryStatusMessage = results.isEmpty ? "Inga spelade matcher än" : ""
        } catch FootballAPIError.unauthorized {
            seasonMatches = []
            secondaryStatusMessage = "Kunde inte hämta säsong just nu"
        } catch FootballAPIError.rateLimited {
            secondaryStatusMessage = "API-gräns nådd — försök igen senare"
        } catch {
            seasonMatches = []
            secondaryStatusMessage = "Kunde inte hämta säsong"
        }
    }

    func refresh() async {
        let selected = UserPreferences.shared.selectedFootballCompetitions
        guard !selected.isEmpty else {
            matches = []
            statusMessage = "Välj ligor under Inställningar → Lägen"
            return
        }

        let catalog = Dictionary(uniqueKeysWithValues: FootballCompetition.catalog.map { ($0.code, $0) })
        let names = Dictionary(uniqueKeysWithValues: catalog.map { ($0.key, $0.value.name) })
        let ofCodes = selected.filter { OpenFootballClient.supports($0) }
        let fdCodes: [String] = selected.filter { catalog[$0]?.provider == .footballData }
        let asLeagueIDs = selected.compactMap { catalog[$0]?.apiSportsLeagueID }
        let needsAPIKey = fdCodes.contains { !OpenFootballClient.supports($0) } || !asLeagueIDs.isEmpty

        if needsAPIKey, !FootballSecrets.hasAnyKey {
            if ofCodes.isEmpty {
                matches = []
                statusMessage = "API-nyckel saknas — lägg in i FootballSecrets.swift och bygg om"
                return
            }
        }

        var combined: [FootballMatch] = []
        var rateLimited = false

        if !ofCodes.isEmpty {
            combined += await OpenFootballClient.fetchMatches(
                codes: Array(ofCodes),
                names: names,
                session: session,
                lookbackDays: Self.resultsLookbackDays,
                lookaheadDays: Self.upcomingLookaheadDays
            )
        }

        combined += await FotMobDataClient.fetchMatches(
            competitionCodes: selected,
            names: names,
            session: session,
            lookbackDays: Self.resultsLookbackDays,
            lookaheadDays: Self.upcomingLookaheadDays
        )

        if FootballSecrets.hasFootballData {
            let key = FootballSecrets.footballDataAPIKey
            do {
                let live = try await fetchFootballData(key: key, query: "status=LIVE")
                combined += live.matches.map(mapFootballDataMatch)
            } catch FootballAPIError.rateLimited {
                rateLimited = true
            } catch {
                // Behåll övrig data.
            }

            if let code = footballDataFocusCode(fdCodes: fdCodes) {
                do {
                    let calendar = Calendar.current
                    let today = Date()
                    let from = calendar.date(byAdding: .day, value: -Self.resultsLookbackDays, to: today) ?? today
                    let to = calendar.date(byAdding: .day, value: Self.upcomingLookaheadDays, to: today) ?? today
                    let fromStr = Self.dayFormatter.string(from: from)
                    let toStr = Self.dayFormatter.string(from: to)
                    let season = try await competitionSeasonYear(code: code)
                    let query = "dateFrom=\(fromStr)&dateTo=\(toStr)&season=\(season)"
                    let response = try await fetchFootballDataCompetitionMatches(
                        code: code,
                        key: key,
                        query: query
                    )
                    combined += response.matches.map(mapFootballDataMatch)
                } catch FootballAPIError.rateLimited {
                    rateLimited = true
                } catch {
                    // Behåll övrig data.
                }
            }
        }

        if FootballSecrets.hasAPISports, !asLeagueIDs.isEmpty {
            do {
                let asMatches = try await APISportsFootballClient.fetchMatches(
                    leagueIDs: asLeagueIDs,
                    apiKey: FootballSecrets.apiFootballKey,
                    session: session
                )
                combined += asMatches
            } catch FootballAPIError.rateLimited {
                rateLimited = true
            } catch {
                // Behåll övrig data.
            }
        }

        let sorted = Self.enrichCrests(Self.sortMatches(mergeMatches(combined)))
        matches = sorted
        if let pinnedID = pinnedHeadlineMatchID,
           !sorted.contains(where: { $0.id == pinnedID }) {
            pinnedHeadlineMatchID = nil
        }

        if sorted.isEmpty {
            statusMessage = needsAPIKey && !FootballSecrets.hasAnyKey
                ? "API-nyckel saknas för valda ligor"
                : "Inga matcher de närmaste veckorna för valda ligor"
        } else if rateLimited {
            statusMessage = ""
        } else {
            statusMessage = ""
        }

        rescheduleTimer(hasLive: sorted.contains { $0.isLive })
    }

    private func scheduleTimer() {
        refreshTimer?.invalidate()
        let interval = matches.contains { $0.isLive } ? 45.0 : 300.0
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refresh()
            }
        }
    }

    private func rescheduleTimer(hasLive: Bool) {
        let wantsFast = hasLive
        let currentFast = (refreshTimer?.timeInterval ?? 300) < 120
        if wantsFast != currentFast || refreshTimer == nil {
            scheduleTimer()
        }
    }

    private func mergeMatches(_ items: [FootballMatch]) -> [FootballMatch] {
        var byKey: [String: FootballMatch] = [:]
        for match in items {
            let key = matchMergeKey(match)
            if let existing = byKey[key] {
                byKey[key] = preferRicherMatch(existing, match)
            } else {
                byKey[key] = match
            }
        }
        return Array(byKey.values)
    }

    private func matchMergeKey(_ match: FootballMatch) -> String {
        let home = NationalTeamFlags.canonicalMergeKey(for: match.homeTeam)
        let away = NationalTeamFlags.canonicalMergeKey(for: match.awayTeam)
        let pair = [home, away].sorted().joined(separator: "|")
        return "\(match.competitionCode)|\(pair)"
    }

    private func normalizeTeamName(_ name: String) -> String {
        NationalTeamFlags.canonicalMergeKey(for: name)
            .replacingOccurrences(of: " fc", with: "")
    }

    private func preferRicherMatch(_ a: FootballMatch, _ b: FootballMatch) -> FootballMatch {
        let chosen: FootballMatch
        if a.isLive != b.isLive {
            chosen = a.isLive ? a : b
        } else if a.homeScore != nil && b.homeScore == nil {
            chosen = a
        } else if b.homeScore != nil && a.homeScore == nil {
            chosen = b
        } else if (a.homeCrestURL != nil || a.awayCrestURL != nil) != (b.homeCrestURL != nil || b.awayCrestURL != nil) {
            chosen = (a.homeCrestURL != nil || a.awayCrestURL != nil) ? a : b
        } else if (a.homeTeamID != nil) != (b.homeTeamID != nil) {
            chosen = a.homeTeamID != nil ? a : b
        } else if a.isFinished != b.isFinished {
            chosen = a.isFinished ? a : b
        } else {
            chosen = a
        }

        let other = chosen.id == a.id ? b : a
        let homeCrest = preferredCrest(chosen.homeCrestURL, other: other.homeCrestURL, teamName: chosen.homeTeam)
        let awayCrest = preferredCrest(chosen.awayCrestURL, other: other.awayCrestURL, teamName: chosen.awayTeam)
        let kickoff = preferredKickoff(primary: chosen, secondary: other)

        if homeCrest == chosen.homeCrestURL,
           awayCrest == chosen.awayCrestURL,
           kickoff == chosen.kickoff {
            return chosen
        }
        return chosen
            .replacingCrests(home: homeCrest, away: awayCrest)
            .replacingKickoff(kickoff)
    }

    private func preferredKickoff(primary: FootballMatch, secondary: FootballMatch) -> Date? {
        [primary, secondary]
            .sorted { matchSourceRank($0) > matchSourceRank($1) }
            .compactMap(\.kickoff)
            .first
    }

    private func matchSourceRank(_ match: FootballMatch) -> Int {
        var rank = 0
        if match.homeTeamID != nil { rank += 10 }
        if match.id > 0 { rank += 5 }
        return rank
    }

    private func preferredCrest(_ primary: URL?, other: URL?, teamName: String) -> URL? {
        NationalTeamFlags.preferredCrest(
            names: [teamName],
            apiCrest: primary ?? other
        ) ?? NationalTeamFlags.url(for: teamName)
    }

    private static func enrichCrests(_ matches: [FootballMatch]) -> [FootballMatch] {
        var crestByTeam: [String: URL] = [:]
        for match in matches {
            let homeKey = NationalTeamFlags.normalizeName(match.homeTeam)
            let awayKey = NationalTeamFlags.normalizeName(match.awayTeam)
            if let url = match.homeCrestURL { crestByTeam[homeKey] = url }
            if let url = match.awayCrestURL { crestByTeam[awayKey] = url }
        }

        return matches.map { match in
            let homeKey = NationalTeamFlags.normalizeName(match.homeTeam)
            let awayKey = NationalTeamFlags.normalizeName(match.awayTeam)
            let home = NationalTeamFlags.preferredCrest(
                names: [match.homeTeam],
                apiCrest: match.homeCrestURL ?? crestByTeam[homeKey]
            ) ?? NationalTeamFlags.url(for: match.homeTeam)
            let away = NationalTeamFlags.preferredCrest(
                names: [match.awayTeam],
                apiCrest: match.awayCrestURL ?? crestByTeam[awayKey]
            ) ?? NationalTeamFlags.url(for: match.awayTeam)

            if home == match.homeCrestURL, away == match.awayCrestURL {
                return match
            }
            return match.replacingCrests(home: home, away: away)
        }
    }

    /// En football-data-hämtning per refresh — prioriterar fokuserad liga, sedan CL/EL, sedan övriga.
    private func footballDataFocusCode(fdCodes: [String]) -> String? {
        if let focus = focusedCompetitionCode, fdCodes.contains(focus) { return focus }
        let extras = fdCodes.filter { !OpenFootballClient.supports($0) }
        if let first = extras.first { return first }
        return fdCodes.first
    }

    private func fetchFootballData(key: String, query: String) async throws -> FootballDataResponse {
        await FootballDataRateLimiter.shared.acquire()
        guard let url = URL(string: "https://api.football-data.org/v4/matches?\(query)") else {
            throw FootballAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.setValue(key, forHTTPHeaderField: "X-Auth-Token")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FootballAPIError.invalidResponse }

        switch http.statusCode {
        case 200:
            return try JSONDecoder().decode(FootballDataResponse.self, from: data)
        case 401, 403:
            throw FootballAPIError.unauthorized
        case 429:
            throw FootballAPIError.rateLimited
        default:
            throw FootballAPIError.http(http.statusCode)
        }
    }

    private func mergeFootballData(live: FootballDataResponse, scheduled: FootballDataResponse) -> [FootballMatch] {
        var byID: [Int: FootballMatch] = [:]
        for item in scheduled.matches + live.matches {
            byID[item.id] = mapFootballDataMatch(item)
        }
        return Array(byID.values)
    }

    private func mapFootballDataMatch(_ item: FootballDataMatch) -> FootballMatch {
        let resolved = resolveFootballDataScore(item.score)
        return FootballMatch(
            id: item.id,
            homeTeamID: item.homeTeam.id,
            awayTeamID: item.awayTeam.id,
            homeTeam: shortName(item.homeTeam),
            awayTeam: shortName(item.awayTeam),
            homeCrestURL: teamCrestURL(
                team: item.homeTeam,
                competitionCode: item.competition.code,
                displayName: shortName(item.homeTeam)
            ),
            awayCrestURL: teamCrestURL(
                team: item.awayTeam,
                competitionCode: item.competition.code,
                displayName: shortName(item.awayTeam)
            ),
            homeScore: resolved.home,
            awayScore: resolved.away,
            scoreNote: resolved.note,
            status: FootballMatchStatus.from(apiStatus: item.status, minute: item.minute, duration: item.score.duration),
            competitionCode: item.competition.code,
            competitionName: item.competition.name,
            minute: item.minute,
            kickoff: parseDate(item.utcDate)
        )
    }

    private func resolveFootballDataScore(_ score: FootballDataScore) -> (home: Int?, away: Int?, note: String?) {
        switch score.duration {
        case "PENALTY_SHOOTOUT":
            let regular = score.regularTime ?? score.fullTime
            let note: String?
            if let pens = score.penalties, let ph = pens.home, let pa = pens.away {
                note = "(\(ph)–\(pa) str)"
            } else {
                note = "(str)"
            }
            return (regular.home, regular.away, note)
        case "EXTRA_TIME":
            if let regular = score.regularTime,
               let rh = regular.home, let ra = regular.away,
               let fh = score.fullTime.home, let fa = score.fullTime.away,
               rh != fh || ra != fa {
                return (rh, ra, "(\(fh)–\(fa) e.f.)")
            }
            return (score.fullTime.home, score.fullTime.away, "e.f.")
        default:
            if let regular = score.regularTime, regular.home != nil {
                return (regular.home, regular.away, nil)
            }
            return (score.fullTime.home, score.fullTime.away, nil)
        }
    }

    private func shortName(_ team: FootballDataTeam) -> String {
        if let short = team.shortName, !short.isEmpty { return short }
        if let tla = team.tla, !tla.isEmpty { return tla }
        return team.name
    }

    private func teamCrestURL(team: FootballDataTeam, competitionCode: String, displayName: String) -> URL? {
        let names = [displayName, team.shortName, team.name, team.tla].compactMap { $0 }.filter { !$0.isEmpty }
        let apiCrest = team.crest.flatMap { URL(string: $0) }
        if ["WC", "EC", "WCQ_UEFA"].contains(competitionCode) {
            return NationalTeamFlags.preferredCrest(names: names, apiCrest: apiCrest)
        }
        if let apiCrest { return apiCrest }
        return NationalTeamFlags.url(forTeamNames: names)
    }

    private func crestURL(_ team: FootballDataTeam) -> URL? {
        teamCrestURL(team: team, competitionCode: "", displayName: shortName(team))
    }

    private func parseDate(_ raw: String) -> Date? {
        Self.isoFormatter.date(from: raw) ?? Self.isoFormatterFallback.date(from: raw)
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static func sortMatches(_ items: [FootballMatch]) -> [FootballMatch] {
        items.sorted { lhs, rhs in
            let lhsRank = sortRank(lhs)
            let rhsRank = sortRank(rhs)
            if lhsRank != rhsRank { return lhsRank < rhsRank }
            switch (lhs.isFinished, rhs.isFinished) {
            case (true, true):
                return (lhs.kickoff ?? .distantPast) > (rhs.kickoff ?? .distantPast)
            default:
                return (lhs.kickoff ?? .distantFuture) < (rhs.kickoff ?? .distantFuture)
            }
        }
    }

    /// Live → kommande → avslutade.
    private static func sortRank(_ match: FootballMatch) -> Int {
        if match.isLive { return 0 }
        if match.isScheduled { return 1 }
        if match.isFinished { return 2 }
        return 3
    }

    private func hasAPIKey(for provider: FootballProvider) -> Bool {
        switch provider {
        case .footballData: FootballSecrets.hasFootballData
        case .apiSports: FootballSecrets.hasAPISports
        }
    }

    private func fetchStandings(for competition: FootballCompetition) async throws -> [FootballStandingGroup] {
        switch competition.provider {
        case .footballData:
            return try await fetchFootballDataStandings(code: competition.code)
        case .apiSports:
            guard let leagueID = competition.apiSportsLeagueID else { return [] }
            let rows = try await APISportsFootballClient.fetchStandings(
                leagueID: leagueID,
                apiKey: FootballSecrets.apiFootballKey,
                session: session
            )
            guard !rows.isEmpty else { return [] }
            return [FootballStandingGroup(id: "TOTAL", name: "", rows: rows)]
        }
    }

    private func fetchSeasonMatches(for competition: FootballCompetition) async throws -> [FootballMatch] {
        if OpenFootballClient.supports(competition.code),
           let ofSeason = await OpenFootballClient.fetchSeasonFinishedMatches(
               code: competition.code,
               name: competition.name,
               session: session
           ), !ofSeason.isEmpty {
            return ofSeason
        }

        switch competition.provider {
        case .footballData:
            return try await fetchFootballDataSeasonMatches(code: competition.code)
        case .apiSports:
            guard let leagueID = competition.apiSportsLeagueID else { return [] }
            return try await APISportsFootballClient.fetchSeasonFinishedMatches(
                leagueID: leagueID,
                apiKey: FootballSecrets.apiFootballKey,
                session: session
            )
        }
    }

    private func fetchFootballDataStandings(code: String) async throws -> [FootballStandingGroup] {
        await FootballDataRateLimiter.shared.acquire()
        guard let url = URL(string: "https://api.football-data.org/v4/competitions/\(code)/standings") else {
            throw FootballAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.setValue(FootballSecrets.footballDataAPIKey, forHTTPHeaderField: "X-Auth-Token")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FootballAPIError.invalidResponse }

        switch http.statusCode {
        case 200:
            let decoded = try JSONDecoder().decode(FootballDataStandingsResponse.self, from: data)
            let groups = decoded.standings
                .filter { !$0.table.isEmpty }
                .compactMap { group -> FootballStandingGroup? in
                    let rows = group.table.map { row in
                        let teamName = shortName(row.team)
                        return FootballStandingRow(
                            id: row.team.id ?? row.position,
                            position: row.position,
                            teamName: teamName,
                            crestURL: enrichedStandingCrest(team: row.team, code: code, name: teamName),
                            played: row.playedGames,
                            won: row.won,
                            drawn: row.draw,
                            lost: row.lost,
                            points: row.points,
                            goalsFor: row.goalsFor,
                            goalsAgainst: row.goalsAgainst,
                            groupName: localizedGroupName(group.group)
                        )
                    }
                    let label = localizedGroupName(group.group)
                    let id = group.group ?? "TOTAL"
                    return FootballStandingGroup(id: id, name: label, rows: rows)
                }

            if groups.count > 1 {
                return groups.sorted { lhs, rhs in
                    groupSortKey(lhs.name).localizedStandardCompare(groupSortKey(rhs.name)) == .orderedAscending
                }
            }
            return groups
        case 401, 403:
            throw FootballAPIError.unauthorized
        case 429:
            throw FootballAPIError.rateLimited
        default:
            throw FootballAPIError.http(http.statusCode)
        }
    }

    private func localizedGroupName(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        if raw.hasPrefix("Group ") {
            return "Grupp \(raw.replacingOccurrences(of: "Group ", with: ""))"
        }
        return raw
    }

    private func groupSortKey(_ name: String) -> String {
        if name.hasPrefix("Grupp ") {
            return name.replacingOccurrences(of: "Grupp ", with: "")
        }
        return name
    }

    private func enrichedStandingCrest(team: FootballDataTeam, code: String, name: String) -> URL? {
        let names = [name, team.shortName, team.name, team.tla].compactMap { $0 }.filter { !$0.isEmpty }
        let apiCrest = team.crest.flatMap { URL(string: $0) }
        if ["WC", "EC", "WCQ_UEFA"].contains(code) {
            return NationalTeamFlags.preferredCrest(names: names, apiCrest: apiCrest)
        }
        return teamCrestURL(team: team, competitionCode: code, displayName: name)
    }

    private static func enrichStandingGroups(_ groups: [FootballStandingGroup]) -> [FootballStandingGroup] {
        var crestByTeam: [String: URL] = [:]
        for group in groups {
            for row in group.rows {
                if let url = row.crestURL {
                    crestByTeam[NationalTeamFlags.normalizeName(row.teamName)] = url
                }
            }
        }

        return groups.map { group in
            let rows = group.rows.map { row in
                let key = NationalTeamFlags.normalizeName(row.teamName)
                let crest = NationalTeamFlags.preferredCrest(
                    names: [row.teamName],
                    apiCrest: row.crestURL ?? crestByTeam[key]
                ) ?? NationalTeamFlags.url(for: row.teamName)
                if crest == row.crestURL { return row }
                return FootballStandingRow(
                    id: row.id,
                    position: row.position,
                    teamName: row.teamName,
                    crestURL: crest,
                    played: row.played,
                    won: row.won,
                    drawn: row.drawn,
                    lost: row.lost,
                    points: row.points,
                    goalsFor: row.goalsFor,
                    goalsAgainst: row.goalsAgainst,
                    groupName: row.groupName
                )
            }
            return FootballStandingGroup(id: group.id, name: group.name, rows: rows)
        }
    }

    private func fetchFootballDataSeasonMatches(code: String) async throws -> [FootballMatch] {
        let season = try await competitionSeasonYear(code: code)
        let key = FootballSecrets.footballDataAPIKey
        var all: [FootballMatch] = []
        var offset = 0
        let limit = 100

        while true {
            let query = "season=\(season)&status=FINISHED&limit=\(limit)&offset=\(offset)"
            let response = try await fetchFootballDataCompetitionMatches(code: code, key: key, query: query)
            all += response.matches.map(mapFootballDataMatch)
            guard response.matches.count == limit else { break }
            offset += limit
            if offset > 400 { break }
        }

        return all.sorted { ($0.kickoff ?? .distantPast) > ($1.kickoff ?? .distantPast) }
    }

    private func competitionSeasonYear(code: String) async throws -> Int {
        if let cached = competitionSeasonCache[code] { return cached }
        guard FootballSecrets.hasFootballData else { return FootballSeason.startYear() }

        await FootballDataRateLimiter.shared.acquire()
        guard let url = URL(string: "https://api.football-data.org/v4/competitions/\(code)") else {
            throw FootballAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.setValue(FootballSecrets.footballDataAPIKey, forHTTPHeaderField: "X-Auth-Token")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FootballAPIError.invalidResponse }
        guard http.statusCode == 200 else {
            let fallback = FootballSeason.startYear()
            competitionSeasonCache[code] = fallback
            return fallback
        }

        let detail = try JSONDecoder().decode(FootballDataCompetitionDetail.self, from: data)
        let year = Int(detail.currentSeason.startDate.prefix(4)) ?? FootballSeason.startYear()
        competitionSeasonCache[code] = year
        return year
    }

    private func fetchFootballDataTeamInfo(
        ref: FootballTeamRef,
        standing: FootballStandingRow?
    ) async throws -> FootballTeamInfo {
        await FootballDataRateLimiter.shared.acquire()
        guard let url = URL(string: "https://api.football-data.org/v4/teams/\(ref.id)") else {
            throw FootballAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.setValue(FootballSecrets.footballDataAPIKey, forHTTPHeaderField: "X-Auth-Token")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FootballAPIError.invalidResponse }

        switch http.statusCode {
        case 200:
            let decoded = try JSONDecoder().decode(FootballDataTeamDetail.self, from: data)
            return FootballTeamInfo(
                ref: ref,
                fullName: decoded.name,
                founded: decoded.founded,
                venue: decoded.venue,
                coach: decoded.coach?.name,
                website: decoded.website.flatMap { URL(string: $0) },
                clubColors: decoded.clubColors,
                standingRow: standing
            )
        case 401, 403:
            throw FootballAPIError.unauthorized
        case 429:
            throw FootballAPIError.rateLimited
        default:
            throw FootballAPIError.http(http.statusCode)
        }
    }

    private func fetchFootballDataCompetitionMatches(
        code: String,
        key: String,
        query: String
    ) async throws -> FootballDataResponse {
        await FootballDataRateLimiter.shared.acquire()
        guard let url = URL(string: "https://api.football-data.org/v4/competitions/\(code)/matches?\(query)") else {
            throw FootballAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.setValue(key, forHTTPHeaderField: "X-Auth-Token")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FootballAPIError.invalidResponse }

        switch http.statusCode {
        case 200:
            return try JSONDecoder().decode(FootballDataResponse.self, from: data)
        case 401, 403:
            throw FootballAPIError.unauthorized
        case 429:
            throw FootballAPIError.rateLimited
        default:
            throw FootballAPIError.http(http.statusCode)
        }
    }
}

private struct FootballDataStandingsResponse: Decodable {
    let standings: [FootballDataStandingsGroup]
}

private struct FootballDataStandingsGroup: Decodable {
    let type: String
    let group: String?
    let table: [FootballDataStandingRow]
}

private struct FootballDataStandingRow: Decodable {
    let position: Int
    let team: FootballDataTeam
    let playedGames: Int
    let won: Int
    let draw: Int
    let lost: Int
    let points: Int
    let goalsFor: Int
    let goalsAgainst: Int
}

private struct FootballDataResponse: Decodable {
    let matches: [FootballDataMatch]
}

private struct FootballDataMatch: Decodable {
    let id: Int
    let utcDate: String
    let status: String
    let minute: Int?
    let competition: FootballDataCompetition
    let homeTeam: FootballDataTeam
    let awayTeam: FootballDataTeam
    let score: FootballDataScore
}

private struct FootballDataCompetition: Decodable {
    let code: String
    let name: String
}

private struct FootballDataTeam: Decodable {
    let id: Int?
    let name: String
    let shortName: String?
    let tla: String?
    let crest: String?
}

private struct FootballDataCompetitionDetail: Decodable {
    let currentSeason: FootballDataSeasonDetail
}

private struct FootballDataSeasonDetail: Decodable {
    let startDate: String
}

private struct FootballDataScore: Decodable {
    let duration: String?
    let fullTime: FootballDataScoreLine
    let regularTime: FootballDataScoreLine?
    let extraTime: FootballDataScoreLine?
    let penalties: FootballDataScoreLine?

    enum CodingKeys: String, CodingKey {
        case duration, fullTime, regularTime, extraTime, penalties
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        duration = try c.decodeIfPresent(String.self, forKey: .duration)
        fullTime = try c.decodeIfPresent(FootballDataScoreLine.self, forKey: .fullTime) ?? FootballDataScoreLine(home: nil, away: nil)
        regularTime = try c.decodeIfPresent(FootballDataScoreLine.self, forKey: .regularTime)
        extraTime = try c.decodeIfPresent(FootballDataScoreLine.self, forKey: .extraTime)
        penalties = try c.decodeIfPresent(FootballDataScoreLine.self, forKey: .penalties)
    }
}

private struct FootballDataScoreLine: Decodable {
    let home: Int?
    let away: Int?
}

private struct FootballDataTeamDetail: Decodable {
    let name: String
    let founded: Int?
    let venue: String?
    let website: String?
    let clubColors: String?
    let coach: FootballDataCoach?
}

private struct FootballDataCoach: Decodable {
    let name: String?
}
