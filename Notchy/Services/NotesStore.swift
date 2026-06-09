import Combine
import Foundation

@MainActor
final class NotesStore: ObservableObject {
    @Published var text: String {
        didSet { persist() }
    }

    private static let storageKey = "notchy.notes.text"

    init() {
        text = UserDefaults.standard.string(forKey: Self.storageKey) ?? ""
    }

    var preview: String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Tom anteckning" }
        return trimmed.components(separatedBy: .newlines).first ?? trimmed
    }

    var wordCount: Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    func clear() {
        text = ""
    }

    private func persist() {
        UserDefaults.standard.set(text, forKey: Self.storageKey)
    }
}
