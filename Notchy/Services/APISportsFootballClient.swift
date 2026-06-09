import Foundation

/// api-football.com — Allsvenskan och andra ligor utanför football-data.org.
enum APISportsFootballClient {
    private static let baseURL = "https://v3.football.api-sports.io"
    private static let idOffset = 2_000_000_000

    static func fetchMatches(
        leagueIDs: [Int],
        apiKey: String,
        session: URLSession
    ) async throws -> [FootballMatch] {
        guard !leagueIDs.isEmpty else { return [] }

        let season = currentSeasonYear()
        let today = dayFormatter.string(from: Date())

        var results: [FootballMatch] = []
        for leagueID in leagueIDs {
            let query = "league=\(leagueID)&season=\(season)&date=\(today)"
            let live = try await request(path: "fixtures", query: "league=\(leagueID)&season=\(season)&live=all", apiKey: apiKey, session: session)
            let scheduled = try await request(path: "fixtures", query: query, apiKey: apiKey, session: session)

            var byID: [Int: FootballMatch] = [:]
            for item in scheduled + live {
                guard leagueIDs.contains(item.league.id) else { continue }
                byID[item.fixture.id] = map(item)
            }
            results.append(contentsOf: byID.values)
        }
        return results
    }

    private static func request(
        path: String,
        query: String,
        apiKey: String,
        session: URLSession
    ) async throws -> [APISportsFixtureItem] {
        guard let url = URL(string: "\(baseURL)/\(path)?\(query)") else {
            throw FootballAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "x-apisports-key")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FootballAPIError.invalidResponse }

        switch http.statusCode {
        case 200:
            let decoded = try JSONDecoder().decode(APISportsResponse.self, from: data)
            return decoded.response
        case 401, 403:
            throw FootballAPIError.unauthorized
        case 429:
            throw FootballAPIError.rateLimited
        default:
            throw FootballAPIError.http(http.statusCode)
        }
    }

    private static func map(_ item: APISportsFixtureItem) -> FootballMatch {
        let status = item.fixture.status
        let code = competitionCode(for: item.league.id)
        return FootballMatch(
            id: idOffset + item.fixture.id,
            homeTeam: shortName(item.teams.home.name),
            awayTeam: shortName(item.teams.away.name),
            homeScore: item.goals.home,
            awayScore: item.goals.away,
            status: mapStatus(short: status.short, elapsed: status.elapsed),
            competitionCode: code,
            competitionName: item.league.name,
            minute: status.elapsed,
            kickoff: parseDate(item.fixture.date)
        )
    }

    private static func competitionCode(for leagueID: Int) -> String {
        FootballCompetition.catalog.first { $0.apiSportsLeagueID == leagueID }?.code ?? "L\(leagueID)"
    }

    private static func mapStatus(short: String, elapsed: Int?) -> FootballMatchStatus {
        switch short.uppercased() {
        case "1H", "2H", "ET", "BT", "P", "LIVE":
            return .live(minute: elapsed)
        case "HT":
            return .halftime
        case "FT", "AET", "PEN":
            return .finished
        case "PST":
            return .postponed
        case "CANC", "ABD", "AWD", "WO":
            return .cancelled
        default:
            return .scheduled
        }
    }

    private static func shortName(_ name: String) -> String {
        name.count > 14 ? String(name.prefix(12)) + "…" : name
    }

    private static func currentSeasonYear() -> Int {
        Calendar.current.component(.year, from: Date())
    }

    private static func parseDate(_ raw: String) -> Date? {
        ISO8601DateFormatter().date(from: raw)
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
}

private struct APISportsResponse: Decodable {
    let response: [APISportsFixtureItem]
}

private struct APISportsFixtureItem: Decodable {
    let fixture: APISportsFixture
    let league: APISportsLeague
    let teams: APISportsTeams
    let goals: APISportsGoals
}

private struct APISportsFixture: Decodable {
    let id: Int
    let date: String
    let status: APISportsStatus
}

private struct APISportsStatus: Decodable {
    let short: String
    let elapsed: Int?
}

private struct APISportsLeague: Decodable {
    let id: Int
    let name: String
}

private struct APISportsTeams: Decodable {
    let home: APISportsTeam
    let away: APISportsTeam
}

private struct APISportsTeam: Decodable {
    let name: String
}

private struct APISportsGoals: Decodable {
    let home: Int?
    let away: Int?
}
