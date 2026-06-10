import Foundation

/// Hämtar matcher via FotMobs inofficiella `api/data/matches`-endpoint (gratis, ingen nyckel).
enum FotMobDataClient {
    private static let baseURL = "https://www.fotmob.com/api/data/matches"
    private static let userAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

    /// FotMob league-id per Notchy competition code (gruppligor matchas via namn).
    private static let leagueIDsByCode: [String: Set<Int>] = [
        "PL": [47],
        "PD": [87],
        "SA": [55],
        "BL1": [54],
        "FL1": [53],
        "DED": [57],
        "PPL": [61],
        "TSL": [71],
        "ALLSV": [67],
        "CL": [42],
        "EL": [73],
        "EC": [50],
        "WC": [77],
        "CLI": [45],
        "WCQ_UEFA": [10607],
    ]

    static func fetchMatches(
        competitionCodes: Set<String>,
        names: [String: String],
        session: URLSession,
        lookbackDays: Int,
        lookaheadDays: Int
    ) async -> [FootballMatch] {
        guard !competitionCodes.isEmpty else { return [] }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let from = calendar.date(byAdding: .day, value: -lookbackDays, to: today) ?? today
        let to = calendar.date(byAdding: .day, value: lookaheadDays, to: today) ?? today

        var dates: [Date] = []
        var cursor = from
        while cursor <= to {
            dates.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        var results: [FootballMatch] = []
        await withTaskGroup(of: [FootballMatch].self) { group in
            for date in dates {
                group.addTask {
                    await matches(on: date, competitionCodes: competitionCodes, names: names, session: session)
                }
            }
            for await batch in group {
                results.append(contentsOf: batch)
            }
        }
        return results
    }

    private static func matches(
        on date: Date,
        competitionCodes: Set<String>,
        names: [String: String],
        session: URLSession
    ) async -> [FootballMatch] {
        let key = dayKey(for: date)
        guard let url = URL(string: "\(baseURL)?date=\(key)") else { return [] }

        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.fotmob.com/", forHTTPHeaderField: "Referer")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return []
            }
            let decoded = try JSONDecoder().decode(FotMobDayResponse.self, from: data)
            return decoded.leagues.flatMap { league in
                guard let code = competitionCode(for: league, selected: competitionCodes) else { return [] as [FootballMatch] }
                let competitionName = names[code] ?? league.name ?? code
                return (league.matches ?? []).compactMap { map($0, competitionCode: code, competitionName: competitionName) }
            }
        } catch {
            return []
        }
    }

    private static func competitionCode(for league: FotMobLeague, selected: Set<String>) -> String? {
        if let id = league.id {
            for code in selected {
                if leagueIDsByCode[code]?.contains(id) == true { return code }
            }
        }
        if let primaryId = league.primaryId {
            for code in selected {
                if leagueIDsByCode[code]?.contains(primaryId) == true { return code }
            }
        }
        let name = (league.name ?? "").lowercased()
        if selected.contains("WC"), name.contains("world cup") { return "WC" }
        if selected.contains("CL"), name.contains("champions league") { return "CL" }
        if selected.contains("EL"), name.contains("europa league"), !name.contains("conference") { return "EL" }
        return nil
    }

    private static func map(_ item: FotMobMatch, competitionCode: String, competitionName: String) -> FootballMatch? {
        let homeName = item.home.longName ?? item.home.name
        let awayName = item.away.longName ?? item.away.name
        guard !homeName.isEmpty, !awayName.isEmpty else { return nil }

        let kickoff = parseUTC(item.status?.utcTime)
        let minute = liveMinute(from: item.status)
        let status = mapStatus(item.status, minute: minute)
        let (homeScore, awayScore) = scores(from: item, status: status)

        return FootballMatch(
            id: item.id,
            homeTeamID: item.home.id,
            awayTeamID: item.away.id,
            homeTeam: homeName,
            awayTeam: awayName,
            homeCrestURL: crestForTeam(id: item.home.id, name: homeName),
            awayCrestURL: crestForTeam(id: item.away.id, name: awayName),
            homeScore: homeScore,
            awayScore: awayScore,
            scoreNote: nil,
            status: status,
            competitionCode: competitionCode,
            competitionName: competitionName,
            minute: minute,
            kickoff: kickoff
        )
    }

    private static func mapStatus(_ status: FotMobStatus?, minute: Int?) -> FootballMatchStatus {
        guard let status else { return .scheduled }
        if status.cancelled == true { return .cancelled }
        if status.finished == true { return .finished }
        if status.started == true {
            if status.reason?.short == "HT" {
                return .halftime
            }
            return .live(minute: minute)
        }
        return .scheduled
    }

    private static func scores(from item: FotMobMatch, status: FootballMatchStatus) -> (Int?, Int?) {
        guard status.isFinished || status.isLive else { return (nil, nil) }
        return (item.home.score, item.away.score)
    }

    private static func liveMinute(from status: FotMobStatus?) -> Int? {
        guard status?.started == true, status?.finished != true else { return nil }
        if let short = status?.reason?.short, short.hasSuffix("'") {
            return Int(short.dropLast())
        }
        return nil
    }

    private static func teamCrestURL(_ teamID: Int) -> URL? {
        URL(string: "https://images.fotmob.com/image_resources/logo/teamlogo/\(teamID).png")
    }

    private static func crestForTeam(id: Int, name: String) -> URL? {
        if NationalTeamFlags.isPlaceholder(name) { return nil }
        return teamCrestURL(id) ?? NationalTeamFlags.url(for: name)
    }

    private static func parseUTC(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: raw) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: raw)
    }

    private static func dayKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: date)
    }
}

private struct FotMobDayResponse: Decodable {
    let leagues: [FotMobLeague]
}

private struct FotMobLeague: Decodable {
    let id: Int?
    let primaryId: Int?
    let name: String?
    let matches: [FotMobMatch]?
}

private struct FotMobMatch: Decodable {
    let id: Int
    let home: FotMobTeam
    let away: FotMobTeam
    let status: FotMobStatus?
}

private struct FotMobTeam: Decodable {
    let id: Int
    let name: String
    let longName: String?
    let score: Int?
}

private struct FotMobStatus: Decodable {
    let utcTime: String?
    let started: Bool?
    let finished: Bool?
    let cancelled: Bool?
    let ongoing: Bool?
    let reason: FotMobReason?
}

private struct FotMobReason: Decodable {
    let short: String?
}
