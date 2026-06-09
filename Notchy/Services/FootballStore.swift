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
    let homeTeam: String
    let awayTeam: String
    let homeScore: Int?
    let awayScore: Int?
    let status: FootballMatchStatus
    let competitionCode: String
    let competitionName: String
    let minute: Int?
    let kickoff: Date?

    var isLive: Bool { status.isLive }

    var scoreLine: String {
        if let homeScore, let awayScore {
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

    var statusLabel: String {
        switch status {
        case .scheduled:
            guard let kickoff else { return "Kommande" }
            return Self.timeFormatter.string(from: kickoff)
        case .live(let min):
            return min.map { "\($0)'" } ?? "LIVE"
        case .halftime:
            return "HT"
        case .finished:
            return "FT"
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

    static func from(apiStatus: String, minute: Int?) -> FootballMatchStatus {
        switch apiStatus.uppercased() {
        case "IN_PLAY", "LIVE":
            return .live(minute: minute)
        case "PAUSED":
            return .halftime
        case "FINISHED":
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
    @Published private(set) var matches: [FootballMatch] = []
    @Published private(set) var statusMessage = "Hämtar matcher…"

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
    }

    var headlineMatch: FootballMatch? {
        matches.first { $0.isLive } ?? matches.first
    }

    func startMonitoring() {
        Task { await refresh() }
        scheduleTimer()
    }

    func stopMonitoring() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() async {
        let selected = UserPreferences.shared.selectedFootballCompetitions
        guard !selected.isEmpty else {
            matches = []
            statusMessage = "Välj ligor under Inställningar → Lägen"
            return
        }

        guard FootballSecrets.hasAnyKey else {
            matches = []
            statusMessage = "Inga matcher tillgängliga just nu"
            return
        }

        let catalog = Dictionary(uniqueKeysWithValues: FootballCompetition.catalog.map { ($0.code, $0) })
        let fdCodes = selected.filter { catalog[$0]?.provider == .footballData }
        let asLeagueIDs = selected.compactMap { catalog[$0]?.apiSportsLeagueID }

        do {
            var combined: [FootballMatch] = []

            if FootballSecrets.hasFootballData, !fdCodes.isEmpty {
                let today = Self.dayFormatter.string(from: Date())
                let tomorrow = Self.dayFormatter.string(from: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())
                let key = FootballSecrets.footballDataAPIKey

                async let liveData = fetchFootballData(key: key, query: "status=LIVE")
                async let todayData = fetchFootballData(key: key, query: "dateFrom=\(today)&dateTo=\(tomorrow)")
                combined += try await mergeFootballData(live: liveData, scheduled: todayData)
                    .filter { fdCodes.contains($0.competitionCode) }
            }

            if FootballSecrets.hasAPISports, !asLeagueIDs.isEmpty {
                let asMatches = try await APISportsFootballClient.fetchMatches(
                    leagueIDs: asLeagueIDs,
                    apiKey: FootballSecrets.apiFootballKey,
                    session: session
                )
                combined += asMatches
            }

            var byID: [Int: FootballMatch] = [:]
            for match in combined {
                byID[match.id] = match
            }

            let sorted = byID.values.sorted { lhs, rhs in
                if lhs.isLive != rhs.isLive { return lhs.isLive }
                return (lhs.kickoff ?? .distantFuture) < (rhs.kickoff ?? .distantFuture)
            }

            matches = sorted
            statusMessage = sorted.isEmpty ? "Inga matcher idag för valda ligor" : ""
            rescheduleTimer(hasLive: sorted.contains { $0.isLive })
        } catch FootballAPIError.unauthorized {
            matches = []
            statusMessage = "Kunde inte hämta matcher just nu"
        } catch FootballAPIError.rateLimited {
            statusMessage = "Uppdaterar snart igen…"
        } catch {
            matches = []
            statusMessage = "Kunde inte hämta matcher"
        }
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

    private func fetchFootballData(key: String, query: String) async throws -> FootballDataResponse {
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
        FootballMatch(
            id: item.id,
            homeTeam: shortName(item.homeTeam),
            awayTeam: shortName(item.awayTeam),
            homeScore: item.score.fullTime.home ?? item.score.regularTime?.home,
            awayScore: item.score.fullTime.away ?? item.score.regularTime?.away,
            status: FootballMatchStatus.from(apiStatus: item.status, minute: item.minute),
            competitionCode: item.competition.code,
            competitionName: item.competition.name,
            minute: item.minute,
            kickoff: parseDate(item.utcDate)
        )
    }

    private func shortName(_ team: FootballDataTeam) -> String {
        if let short = team.shortName, !short.isEmpty { return short }
        if let tla = team.tla, !tla.isEmpty { return tla }
        return team.name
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
    let name: String
    let shortName: String?
    let tla: String?
}

private struct FootballDataScore: Decodable {
    let fullTime: FootballDataScoreLine
    let regularTime: FootballDataScoreLine?

    enum CodingKeys: String, CodingKey {
        case fullTime, regularTime
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fullTime = try c.decodeIfPresent(FootballDataScoreLine.self, forKey: .fullTime) ?? FootballDataScoreLine(home: nil, away: nil)
        regularTime = try c.decodeIfPresent(FootballDataScoreLine.self, forKey: .regularTime)
    }
}

private struct FootballDataScoreLine: Decodable {
    let home: Int?
    let away: Int?
}
