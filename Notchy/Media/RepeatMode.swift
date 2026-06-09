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
}
