import Foundation

/// Gratis matchdata från openfootball (public domain, GitHub raw JSON).
/// https://github.com/openfootball/football.json
enum OpenFootballClient {
    private static let footballJSONBase = "https://raw.githubusercontent.com/openfootball/football.json/master"
    private static let worldCupBase = "https://raw.githubusercontent.com/openfootball/worldcup.json/master"
    private static let idOffset = -3_000_000_000

    /// competition code → filnamn under säsongsmappen (t.ex. en.1.json).
    private static let leagueFiles: [String: String] = [
        "PL": "en.1.json",
        "PD": "es.1.json",
        "SA": "it.1.json",
        "BL1": "de.1.json",
        "FL1": "fr.1.json",
        "DED": "nl.1.json",
        "PPL": "pt.1.json",
        "TSL": "tr.1.json",
    ]

    static func supports(_ competitionCode: String) -> Bool {
        competitionCode == "WC" || leagueFiles[competitionCode] != nil
    }

    static func fetchMatches(
        codes: [String],
        names: [String: String],
        session: URLSession,
        lookbackDays: Int,
        lookaheadDays: Int
    ) async -> [FootballMatch] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let from = calendar.date(byAdding: .day, value: -lookbackDays, to: today) ?? today
        let to = calendar.date(byAdding: .day, value: lookaheadDays, to: today) ?? today

        var results: [FootballMatch] = []
        await withTaskGroup(of: [FootballMatch].self) { group in
            for code in codes where supports(code) {
                group.addTask {
                    await fetchMatches(
                        code: code,
                        name: names[code] ?? code,
                        session: session,
                        from: from,
                        to: to,
                        finishedOnly: false
                    )
                }
            }
            for await batch in group {
                results += batch
            }
        }
        return results
    }

    static func fetchSeasonFinishedMatches(
        code: String,
        name: String,
        session: URLSession
    ) async -> [FootballMatch]? {
        let all = await fetchMatches(
            code: code,
            name: name,
            session: session,
            from: .distantPast,
            to: .distantFuture,
            finishedOnly: true
        )
        guard !all.isEmpty || supports(code) else { return nil }
        return all.sorted { ($0.kickoff ?? .distantPast) > ($1.kickoff ?? .distantPast) }
    }

    private static func fetchMatches(
        code: String,
        name: String,
        session: URLSession,
        from: Date,
        to: Date,
        finishedOnly: Bool
    ) async -> [FootballMatch] {
        guard let url = datasetURL(for: code) else { return [] }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return [] }
            let decoded = try JSONDecoder().decode(OpenFootballDataset.self, from: data)
            let competitionName = decoded.name ?? name
            return decoded.matches.compactMap { item in
                map(
                    item,
                    competitionCode: code,
                    competitionName: competitionName,
                    from: from,
                    to: to,
                    finishedOnly: finishedOnly
                )
            }
        } catch {
            return []
        }
    }

    private static func datasetURL(for code: String) -> URL? {
        if code == "WC" {
            let year = wcYear()
            return URL(string: "\(worldCupBase)/\(year)/worldcup.json")
        }
        guard let file = leagueFiles[code] else { return nil }
        let folder = seasonFolder()
        return URL(string: "\(footballJSONBase)/\(folder)/\(file)")
    }

    private static func seasonFolder(for date: Date = Date()) -> String {
        let start = FootballSeason.startYear(for: date)
        let endSuffix = String(start + 1).suffix(2)
        return "\(start)-\(endSuffix)"
    }

    private static func wcYear(for date: Date = Date()) -> Int {
        let month = Calendar.current.component(.month, from: date)
        let year = Calendar.current.component(.year, from: date)
        return month >= 6 ? year : year
    }

    private static func map(
        _ item: OpenFootballMatch,
        competitionCode: String,
        competitionName: String,
        from: Date,
        to: Date,
        finishedOnly: Bool
    ) -> FootballMatch? {
        guard let kickoff = parseKickoff(date: item.date, time: item.time) else { return nil }
        let day = Calendar.current.startOfDay(for: kickoff)
        if from != .distantPast, day < Calendar.current.startOfDay(for: from) { return nil }
        if to != .distantFuture, day > Calendar.current.startOfDay(for: to) { return nil }

        let (homeScore, awayScore) = parseScore(item.score)
        let status: FootballMatchStatus
        if let homeScore, let awayScore {
            status = .finished
        } else if kickoff > Date() {
            status = .scheduled
        } else {
            status = .scheduled
        }

        if finishedOnly, !status.isFinished { return nil }

        let home = shortName(item.team1)
        let away = shortName(item.team2)
        let id = stableID(competitionCode: competitionCode, date: item.date, home: home, away: away)

        return FootballMatch(
            id: id,
            homeTeamID: nil,
            awayTeamID: nil,
            homeTeam: home,
            awayTeam: away,
            homeCrestURL: NationalTeamFlags.url(for: home),
            awayCrestURL: NationalTeamFlags.url(for: away),
            homeScore: homeScore,
            awayScore: awayScore,
            scoreNote: nil,
            status: status,
            competitionCode: competitionCode,
            competitionName: competitionName,
            minute: nil,
            kickoff: kickoff
        )
    }

    private static func parseScore(_ raw: OpenFootballScore?) -> (Int?, Int?) {
        guard let raw else { return (nil, nil) }
        if let ft = raw.ft, ft.count >= 2 { return (ft[0], ft[1]) }
        if let flat = raw.flat, flat.count >= 2 { return (flat[0], flat[1]) }
        return (nil, nil)
    }

    private static func parseKickoff(date: String, time: String?) -> Date? {
        if let time, let zoned = parseKickoffWithUTCOffset(date: date, time: time) {
            return zoned
        }

        let clock = normalizedClock(from: time)
        let value = [date, clock].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " ")
        for format in ["yyyy-MM-dd HH:mm", "yyyy-MM-dd H:mm", "yyyy-MM-dd"] {
            let f = DateFormatter()
            f.dateFormat = format
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(identifier: "Europe/Stockholm")
            if let parsed = f.date(from: value) { return parsed }
        }
        return nil
    }

    /// T.ex. `"21:00 UTC-7"` på `"2026-06-13"` → 14 juni 06:00 i Sverige.
    private static func parseKickoffWithUTCOffset(date: String, time: String) -> Date? {
        let trimmed = time.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let match = trimmed.range(
            of: #"^(\d{1,2}:\d{2})\s*UTC([+-]\d{1,2})$"#,
            options: .regularExpression
        ) else { return nil }

        let matched = String(trimmed[match])
        let parts = matched.split(separator: " ")
        guard parts.count == 2 else { return nil }

        let clock = String(parts[0])
        let offsetToken = String(parts[1].dropFirst(3)) // drop "UTC"
        guard let offsetHours = Int(offsetToken) else { return nil }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: offsetHours * 3600)
        return formatter.date(from: "\(date) \(clock)")
    }

    /// VM och andra turneringar använder t.ex. `"13:00 UTC-6"` — plocka bara ut klockslaget.
    private static func normalizedClock(from time: String?) -> String? {
        guard let time else { return nil }
        let trimmed = time.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let match = trimmed.range(of: #"^\d{1,2}:\d{2}"#, options: .regularExpression) {
            return String(trimmed[match])
        }
        return nil
    }

    private static func stableID(competitionCode: String, date: String, home: String, away: String) -> Int {
        var hasher = Hasher()
        hasher.combine(competitionCode)
        hasher.combine(date)
        hasher.combine(home)
        hasher.combine(away)
        return idOffset + abs(hasher.finalize() % 999_999_999)
    }

    private static func shortName(_ name: String) -> String {
        var n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        for suffix in [" FC", " AFC", " CF", " SC"] {
            if n.hasSuffix(suffix) {
                n = String(n.dropLast(suffix.count))
                break
            }
        }
        return n
    }
}

private struct OpenFootballDataset: Decodable {
    let name: String?
    let matches: [OpenFootballMatch]
}

private struct OpenFootballMatch: Decodable {
    let round: String?
    let date: String
    let time: String?
    let team1: String
    let team2: String
    let score: OpenFootballScore?
}

private struct OpenFootballScore: Decodable {
    let ft: [Int]?
    let flat: [Int]?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let array = try? container.decode([Int].self), array.count >= 2 {
            ft = nil
            flat = array
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ft = try c.decodeIfPresent([Int].self, forKey: .ft)
        flat = nil
    }

    private enum CodingKeys: String, CodingKey { case ft }
}
