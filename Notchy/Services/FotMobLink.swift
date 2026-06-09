import AppKit
import Foundation

enum FotMobLink {
    private static let base = URL(string: "https://www.fotmob.com")!

    static func searchURL(query: String) -> URL {
        var components = URLComponents(string: "https://www.fotmob.com/search")!
        components.queryItems = [URLQueryItem(name: "query", value: query)]
        return components.url ?? base
    }

    static func matchURL(_ match: FootballMatch) -> URL {
        searchURL(query: "\(match.homeTeam) \(match.awayTeam)")
    }

    static func teamURL(name: String) -> URL {
        searchURL(query: name)
    }

    static func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }
}
