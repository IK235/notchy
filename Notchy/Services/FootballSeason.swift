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
    let groupName: String?

    var goalDifference: Int { goalsFor - goalsAgainst }

    init(
        id: Int,
        position: Int,
        teamName: String,
        crestURL: URL?,
        played: Int,
        won: Int,
        drawn: Int,
        lost: Int,
        points: Int,
        goalsFor: Int,
        goalsAgainst: Int,
        groupName: String? = nil
    ) {
        self.id = id
        self.position = position
        self.teamName = teamName
        self.crestURL = crestURL
        self.played = played
        self.won = won
        self.drawn = drawn
        self.lost = lost
        self.points = points
        self.goalsFor = goalsFor
        self.goalsAgainst = goalsAgainst
        self.groupName = groupName
    }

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

struct FootballStandingGroup: Identifiable, Equatable {
    let id: String
    let name: String
    let rows: [FootballStandingRow]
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
