import AppKit
import Combine

struct ClipboardItem: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let capturedAt: Date

    var preview: String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= 60 { return trimmed }
        return String(trimmed.prefix(57)) + "..."
    }
}

@MainActor
final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipboardItem] = []

    private var pollTimer: Timer?
    private var lastChangeCount = NSPasteboard.general.changeCount
    private let maxItems = 8

    func startMonitoring() {
        refresh()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkForChanges()
            }
        }
    }

    func stopMonitoring() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    func copyToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        lastChangeCount = NSPasteboard.general.changeCount
    }

    func pasteItem(_ item: ClipboardItem) {
        copyToClipboard(item.text)
    }

    func clearHistory() {
        items.removeAll()
    }

    private func checkForChanges() {
        let current = NSPasteboard.general.changeCount
        guard current != lastChangeCount else { return }
        lastChangeCount = current
        refresh()
    }

    private func refresh() {
        guard let text = NSPasteboard.general.string(forType: .string),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        if let first = items.first, first.text == text { return }

        items.insert(ClipboardItem(text: text, capturedAt: Date()), at: 0)
        if items.count > maxItems {
            items = Array(items.prefix(maxItems))
        }
    }
}
