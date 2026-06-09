import AppKit
import Combine
import Foundation
import UniformTypeIdentifiers

struct ShelfFileItem: Identifiable, Equatable {
    let id: UUID
    let originalName: String
    let storedURL: URL
    let addedAt: Date
    let byteSize: Int64

    var displayName: String {
        let trimmed = originalName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= 28 { return trimmed }
        return String(trimmed.prefix(25)) + "…"
    }
}

@MainActor
final class FileShelfStore: ObservableObject {
    @Published private(set) var items: [ShelfFileItem] = []
    @Published var isDropTargeted = false

    private let maxItems = 8
    private let shelfDirectory: URL
    private let indexFile: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Notchy", isDirectory: true)
        shelfDirectory = base.appendingPathComponent("FileShelf", isDirectory: true)
        indexFile = base.appendingPathComponent("file-shelf-index.json")
        try? FileManager.default.createDirectory(at: shelfDirectory, withIntermediateDirectories: true)
        loadIndex()
    }

    func add(urls: [URL]) {
        guard !urls.isEmpty else { return }
        var added: [ShelfFileItem] = []

        for source in urls {
            guard source.isFileURL else { continue }
            let resolved = source.resolvingSymlinksInPath()
            guard FileManager.default.fileExists(atPath: resolved.path) else { continue }

            let id = UUID()
            let ext = resolved.pathExtension
            let fileName = ext.isEmpty ? id.uuidString : "\(id.uuidString).\(ext)"
            let destination = shelfDirectory.appendingPathComponent(fileName)

            do {
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.copyItem(at: resolved, to: destination)
                let size = (try? FileManager.default.attributesOfItem(atPath: destination.path)[.size] as? Int64) ?? 0
                added.append(
                    ShelfFileItem(
                        id: id,
                        originalName: resolved.lastPathComponent,
                        storedURL: destination,
                        addedAt: Date(),
                        byteSize: size
                    )
                )
            } catch {
                continue
            }
        }

        guard !added.isEmpty else { return }
        items.insert(contentsOf: added.reversed(), at: 0)
        trimAndPersist()
    }

    func remove(_ item: ShelfFileItem) {
        try? FileManager.default.removeItem(at: item.storedURL)
        items.removeAll { $0.id == item.id }
        persistIndex()
    }

    func clearAll() {
        for item in items {
            try? FileManager.default.removeItem(at: item.storedURL)
        }
        items.removeAll()
        persistIndex()
    }

    func revealInFinder(_ item: ShelfFileItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.storedURL])
    }

    func open(_ item: ShelfFileItem) {
        NSWorkspace.shared.open(item.storedURL)
    }

    func icon(for item: ShelfFileItem) -> NSImage {
        NSWorkspace.shared.icon(forFile: item.storedURL.path)
    }

    func itemProvider(for item: ShelfFileItem) -> NSItemProvider {
        NSItemProvider(contentsOf: item.storedURL) ?? NSItemProvider(object: item.storedURL as NSURL)
    }

    private func trimAndPersist() {
        if items.count > maxItems {
            let overflow = items.suffix(from: maxItems)
            for item in overflow {
                try? FileManager.default.removeItem(at: item.storedURL)
            }
            items = Array(items.prefix(maxItems))
        }
        persistIndex()
    }

    private struct IndexEntry: Codable {
        let id: UUID
        let originalName: String
        let fileName: String
        let addedAt: Date
        let byteSize: Int64
    }

    private func persistIndex() {
        let entries = items.map { item in
            IndexEntry(
                id: item.id,
                originalName: item.originalName,
                fileName: item.storedURL.lastPathComponent,
                addedAt: item.addedAt,
                byteSize: item.byteSize
            )
        }
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: indexFile, options: .atomic)
    }

    private func loadIndex() {
        guard let data = try? Data(contentsOf: indexFile),
              let entries = try? JSONDecoder().decode([IndexEntry].self, from: data) else {
            return
        }

        items = entries.compactMap { entry in
            let url = shelfDirectory.appendingPathComponent(entry.fileName)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return ShelfFileItem(
                id: entry.id,
                originalName: entry.originalName,
                storedURL: url,
                addedAt: entry.addedAt,
                byteSize: entry.byteSize
            )
        }
    }
}
