import Foundation

enum FootballSeason {
    /// Startår för pågående säsong (t.ex. 2025 för 2025/26 i de flesta europeiska ligor).
    static func startYear(for date: Date = Date()) -> Int {
        let calendar = Calendar.current
        let month = calendar.component(.month, from: date)
        let year = calendar.component(.year, from: date)
        return month < 7 ? year - 1 : year
    }
}

enum FootballContentTab: String, CaseIterable, Identifiable {
    case matches
    case standings
    case season

    var id: String { rawValue }

    var title: String {
        switch self {
        case .matches: "Matcher"
        case .standings: "Tabell"
        case .season: "Säsong"
        }
    }
}

struct FootballStandingRow: Identifiable, Equatable {
    let id: Int
    let position: Int
    let teamName: String
    let crestURL: URL?
    let played: Int
    let won: Int
    let drawn: Int
    let lost: Int
    let points: Int
    let goalsFor: Int
    let goalsAgainst: Int

    var goalDifference: Int { goalsFor - goalsAgainst }

    func teamRef(competitionCode: String?, provider: FootballProvider) -> FootballTeamRef {
        FootballTeamRef(
            id: id,
            name: teamName,
            crestURL: crestURL,
            competitionCode: competitionCode,
            provider: provider
        )
    }
}

struct FootballTeamRef: Equatable, Hashable {
    let id: Int
    let name: String
    let crestURL: URL?
    let competitionCode: String?
    let provider: FootballProvider
}

struct FootballTeamInfo: Equatable {
    let ref: FootballTeamRef
    let fullName: String
    let founded: Int?
    let venue: String?
    let coach: String?
    let website: URL?
    let clubColors: String?
    let standingRow: FootballStandingRow?
}

enum FootballDetail: Equatable {
    case match(FootballMatch)
    case team(FootballTeamRef)
    case teamMatches(FootballTeamRef)
}
