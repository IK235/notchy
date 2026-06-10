import Foundation

/// Flaggor för landslag när API saknar crest (t.ex. openfootball eller FotMob-platshållare).
enum NationalTeamFlags {
    private static let baseURL = "https://flagcdn.com/w40"

    private static let isoByName: [String: String] = [
        "algeria": "dz",
        "argentina": "ar",
        "australia": "au",
        "austria": "at",
        "belgium": "be",
        "bosnia and herzegovina": "ba",
        "bosnia herzegovina": "ba",
        "bosnia h": "ba",
        "bosnien": "ba",
        "bih": "ba",
        "brazil": "br",
        "cameroon": "cm",
        "canada": "ca",
        "cape verde": "cv",
        "chile": "cl",
        "colombia": "co",
        "costa rica": "cr",
        "croatia": "hr",
        "curacao": "cw",
        "czech republic": "cz",
        "czechia": "cz",
        "denmark": "dk",
        "congo dr": "cd",
        "dr congo": "cd",
        "ecuador": "ec",
        "egypt": "eg",
        "england": "gb-eng",
        "finland": "fi",
        "france": "fr",
        "germany": "de",
        "ghana": "gh",
        "greece": "gr",
        "haiti": "ht",
        "honduras": "hn",
        "iceland": "is",
        "iran": "ir",
        "iraq": "iq",
        "ireland": "ie",
        "israel": "il",
        "italy": "it",
        "ivory coast": "ci",
        "jamaica": "jm",
        "japan": "jp",
        "jordan": "jo",
        "mexico": "mx",
        "morocco": "ma",
        "netherlands": "nl",
        "new zealand": "nz",
        "nigeria": "ng",
        "north macedonia": "mk",
        "northern ireland": "gb-nir",
        "norway": "no",
        "panama": "pa",
        "paraguay": "py",
        "peru": "pe",
        "poland": "pl",
        "portugal": "pt",
        "qatar": "qa",
        "romania": "ro",
        "saudi arabia": "sa",
        "scotland": "gb-sct",
        "senegal": "sn",
        "serbia": "rs",
        "slovakia": "sk",
        "slovenia": "si",
        "south africa": "za",
        "south korea": "kr",
        "korea republic": "kr",
        "spain": "es",
        "sweden": "se",
        "sverige": "se",
        "switzerland": "ch",
        "tunisia": "tn",
        "turkey": "tr",
        "turkiye": "tr",
        "ukraine": "ua",
        "united states": "us",
        "usa": "us",
        "uruguay": "uy",
        "uzbekistan": "uz",
        "wales": "gb-wls",
    ]

    static func url(for teamName: String) -> URL? {
        guard !isPlaceholder(teamName) else { return nil }
        guard let iso = isoCode(for: teamName) else { return nil }
        return URL(string: "\(baseURL)/\(iso).png")
    }

    static func url(forTeamNames names: [String]) -> URL? {
        for name in names where !name.isEmpty {
            if let url = url(for: name) { return url }
        }
        return nil
    }

    static func isFootballDataSVG(_ url: URL) -> Bool {
        url.host?.contains("football-data.org") == true
            && url.pathExtension.lowercased() == "svg"
    }

    /// Prioriterar flagg-PNG framför football-data SVG (sistnämnda laddas ofta inte).
    static func preferredCrest(names: [String], apiCrest: URL?) -> URL? {
        if let flag = url(forTeamNames: names) { return flag }
        if let apiCrest, !isFootballDataSVG(apiCrest) { return apiCrest }
        return apiCrest
    }

    static func isoCode(for teamName: String) -> String? {
        isoByName[normalizeName(teamName)]
    }

    static func canonicalMergeKey(for name: String) -> String {
        let n = normalizeName(name)
        switch n {
        case "usa": return "united states"
        case "turkey", "turkiye": return "turkey"
        case "bosnia h", "bosnia and herzegovina": return "bosnia herzegovina"
        case "korea republic": return "south korea"
        case "czech republic": return "czechia"
        case "dr congo": return "congo dr"
        default: return n
        }
    }

    static func normalizeName(_ name: String) -> String {
        name
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "&", with: "and")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Slutspelsplatshållare som "1A", "W73", "3A/B/C/D/F".
    static func isPlaceholder(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }

        if trimmed.range(of: #"^\d+[A-L]$"#, options: .regularExpression) != nil { return true }
        if trimmed.range(of: #"^W\d+$"#, options: .regularExpression) != nil { return true }
        if trimmed.range(of: #"^L\d+$"#, options: .regularExpression) != nil { return true }
        if trimmed.contains("/"), trimmed.range(of: #"\d+[A-L]"#, options: .regularExpression) != nil {
            return true
        }
        if trimmed.range(of: #"^\d+[A-L]/[\dA-L/]+$"#, options: .regularExpression) != nil {
            return true
        }
        return false
    }
}

extension FootballMatch {
    func replacingCrests(home: URL?, away: URL?) -> FootballMatch {
        FootballMatch(
            id: id,
            homeTeamID: homeTeamID,
            awayTeamID: awayTeamID,
            homeTeam: homeTeam,
            awayTeam: awayTeam,
            homeCrestURL: home,
            awayCrestURL: away,
            homeScore: homeScore,
            awayScore: awayScore,
            scoreNote: scoreNote,
            status: status,
            competitionCode: competitionCode,
            competitionName: competitionName,
            minute: minute,
            kickoff: kickoff
        )
    }

    func replacingKickoff(_ kickoff: Date?) -> FootballMatch {
        FootballMatch(
            id: id,
            homeTeamID: homeTeamID,
            awayTeamID: awayTeamID,
            homeTeam: homeTeam,
            awayTeam: awayTeam,
            homeCrestURL: homeCrestURL,
            awayCrestURL: awayCrestURL,
            homeScore: homeScore,
            awayScore: awayScore,
            scoreNote: scoreNote,
            status: status,
            competitionCode: competitionCode,
            competitionName: competitionName,
            minute: minute,
            kickoff: kickoff
        )
    }
}
