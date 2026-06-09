import Foundation

enum RepeatMode: String, Equatable {
    case off
    case one
    case all

    var iconName: String {
        switch self {
        case .off: "repeat"
        case .one: "repeat.1"
        case .all: "repeat"
        }
    }

    var isActive: Bool {
        self != .off
    }

    func next(for source: MediaSource) -> RepeatMode {
        switch source {
        case .spotify:
            return isActive ? .off : .all
        case .appleMusic:
            switch self {
            case .off: return .one
            case .one: return .all
            case .all: return .off
            }
        case .none, .other:
            return .off
        }
    }
}
