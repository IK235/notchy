import Foundation

/// api-football.com — Allsvenskan och andra ligor utanför football-data.org.
enum APISportsFootballClient {
    private static let baseURL = "https://v3.football.api-sports.io"
    private static let idOffset = 2_000_000_000

    static func fetchStandings(
        leagueID: Int,
        apiKey: String,
        session: URLSession
    ) async throws -> [FootballStandingRow] {
        let season = FootballSeason.startYear()
        let items: [APISportsStandingsItem] = try await performRequest(
            path: "standings",
            query: "league=\(leagueID)&season=\(season)",
            apiKey: apiKey,
            session: session
        )
        guard let first = items.first else { return [] }
        return first.standings.flatMap { group in
            group.map { row in
                FootballStandingRow(
                    id: row.team.id,
                    position: row.rank,
                    teamName: shortName(row.team.name),
                    crestURL: logoURL(row.team.logo),
                    played: row.all.played,
                    won: row.all.win,
                    drawn: row.all.draw,
                    lost: row.all.lose,
                    points: row.points,
                    goalsFor: row.all.goals.for,
                    goalsAgainst: row.all.goals.against
                )
            }
        }
    }

    static func fetchTeamInfo(
        teamID: Int,
        apiKey: String,
        session: URLSession,
        ref: FootballTeamRef,
        standing: FootballStandingRow?
    ) async throws -> FootballTeamInfo {
        let items: [APISportsTeamDetailItem] = try await performRequest(
            path: "teams",
            query: "id=\(teamID)",
            apiKey: apiKey,
            session: session
        )
        guard let item = items.first else {
            return FootballTeamInfo(
                ref: ref,
                fullName: ref.name,
                founded: nil,
                venue: nil,
                coach: nil,
                website: nil,
                clubColors: nil,
                standingRow: standing
            )
        }
        let team = item.team
        return FootballTeamInfo(
            ref: ref,
            fullName: team.name,
            founded: team.founded,
            venue: item.venue?.name,
            coach: nil,
            website: nil,
            clubColors: nil,
            standingRow: standing
        )
    }

    static func fetchSeasonFinishedMatches(
        leagueID: Int,
        apiKey: String,
        session: URLSession
    ) async throws -> [FootballMatch] {
        let season = FootballSeason.startYear()
        let items: [APISportsFixtureItem] = try await performRequest(
            path: "fixtures",
            query: "league=\(leagueID)&season=\(season)&status=FT",
            apiKey: apiKey,
            session: session
        )
        return items.map(map).sorted { ($0.kickoff ?? .distantPast) > ($1.kickoff ?? .distantPast) }
    }

    static func fetchMatches(
        leagueIDs: [Int],
        apiKey: String,
        session: URLSession,
        lookbackDays: Int = 3,
        lookaheadDays: Int = 45
    ) async throws -> [FootballMatch] {
        guard !leagueIDs.isEmpty else { return [] }

        let season = FootballSeason.startYear()
        let calendar = Calendar.current
        let today = Date()
        let from = calendar.date(byAdding: .day, value: -lookbackDays, to: today) ?? today
        let to = calendar.date(byAdding: .day, value: lookaheadDays, to: today) ?? today
        let fromStr = dayFormatter.string(from: from)
        let toStr = dayFormatter.string(from: to)

        var results: [FootballMatch] = []
        for leagueID in leagueIDs {
            let range: [APISportsFixtureItem] = try await performRequest(
                path: "fixtures",
                query: "league=\(leagueID)&season=\(season)&from=\(fromStr)&to=\(toStr)",
                apiKey: apiKey,
                session: session
            )
            let live: [APISportsFixtureItem] = try await performRequest(
                path: "fixtures",
                query: "league=\(leagueID)&season=\(season)&live=all",
                apiKey: apiKey,
                session: session
            )

            var byID: [Int: FootballMatch] = [:]
            for item in range + live where leagueIDs.contains(item.league.id) {
                byID[item.fixture.id] = map(item)
            }
            results.append(contentsOf: byID.values)
        }
        return results
    }

    private static func performRequest<T: Decodable>(
        path: String,
        query: String,
        apiKey: String,
        session: URLSession
    ) async throws -> T {
        guard let url = URL(string: "\(baseURL)/\(path)?\(query)") else {
            throw FootballAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "x-apisports-key")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FootballAPIError.invalidResponse }

        switch http.statusCode {
        case 200:
            return try JSONDecoder().decode(APISportsResponse<T>.self, from: data).response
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
        let (home, away, note) = resolveScore(short: status.short, goals: item.goals, score: item.score)
        return FootballMatch(
            id: idOffset + item.fixture.id,
            homeTeamID: item.teams.home.id,
            awayTeamID: item.teams.away.id,
            homeTeam: shortName(item.teams.home.name),
            awayTeam: shortName(item.teams.away.name),
            homeCrestURL: logoURL(item.teams.home.logo),
            awayCrestURL: logoURL(item.teams.away.logo),
            homeScore: home,
            awayScore: away,
            scoreNote: note,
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

    private static func resolveScore(
        short: String,
        goals: APISportsGoals,
        score: APISportsFullScore?
    ) -> (Int?, Int?, String?) {
        if short.uppercased() == "PEN", let full = score?.fulltime, let pens = score?.penalty {
            return (full.home, full.away, "(\(pens.home ?? 0)–\(pens.away ?? 0) str)")
        }
        return (goals.home, goals.away, nil)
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

    private static func logoURL(_ raw: String?) -> URL? {
        guard let raw, let url = URL(string: raw) else { return nil }
        return url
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

private struct APISportsResponse<T: Decodable>: Decodable {
    let response: T
}

private struct APISportsStandingsItem: Decodable {
    let standings: [[APISportsStandingRow]]
}

private struct APISportsStandingRow: Decodable {
    let rank: Int
    let team: APISportsStandingTeam
    let points: Int
    let goalsDiff: Int
    let all: APISportsStandingStats
}

private struct APISportsStandingTeam: Decodable {
    let id: Int
    let name: String
    let logo: String?
}

private struct APISportsStandingStats: Decodable {
    let played: Int
    let win: Int
    let draw: Int
    let lose: Int
    let goals: APISportsStandingGoals
}

private struct APISportsStandingGoals: Decodable {
    let `for`: Int
    let against: Int

    enum CodingKeys: String, CodingKey {
        case `for` = "for"
        case against
    }
}

private struct APISportsFixtureItem: Decodable {
    let fixture: APISportsFixture
    let league: APISportsLeague
    let teams: APISportsTeams
    let goals: APISportsGoals
    let score: APISportsFullScore?
}

private struct APISportsFullScore: Decodable {
    let fulltime: APISportsGoals?
    let penalty: APISportsGoals?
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
    let id: Int?
    let name: String
    let logo: String?
}

private struct APISportsTeamDetailItem: Decodable {
    let team: APISportsTeamDetail
    let venue: APISportsVenue?
}

private struct APISportsTeamDetail: Decodable {
    let name: String
    let founded: Int?
}

private struct APISportsVenue: Decodable {
    let name: String?
}

private struct APISportsGoals: Decodable {
    let home: Int?
    let away: Int?
}
