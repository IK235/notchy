import SwiftUI
import UniformTypeIdentifiers

struct ClipboardModeView: View {
    @EnvironmentObject private var appState: AppState

    private var shelf: FileShelfStore { appState.fileShelfStore }
    private var clipboard: ClipboardStore { appState.clipboardStore }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            fileShelfSection
            clipboardSection
        }
    }

    private var fileShelfSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Filhylla")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                if !shelf.items.isEmpty {
                    Button("Rensa filer") {
                        shelf.clearAll()
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.4))
                }
            }

            fileDropZone

            if !shelf.items.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(shelf.items) { item in
                            FileShelfItemView(item: item, shelf: shelf)
                        }
                    }
                }
                .frame(maxHeight: 58)
            }
        }
    }

    private var fileDropZone: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(
                shelf.isDropTargeted ? Color.purple.opacity(0.9) : Color.white.opacity(0.14),
                style: StrokeStyle(lineWidth: 1.5, dash: shelf.isDropTargeted ? [] : [5, 4])
            )
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(shelf.isDropTargeted ? Color.purple.opacity(0.14) : Color.white.opacity(0.04))
            }
            .frame(height: 44)
            .overlay {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.doc")
                        .font(.system(size: 12, weight: .semibold))
                    Text(shelf.isDropTargeted ? "Släpp för att spara" : "Släpp filer här")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(shelf.isDropTargeted ? Color.purple.opacity(0.95) : .white.opacity(0.45))
            }
            .onDrop(of: [.fileURL], isTargeted: dropTargetBinding) { providers in
                handleDrop(providers)
            }
    }

    private var clipboardSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Senaste urklipp")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                if !clipboard.items.isEmpty {
                    Button("Rensa") {
                        clipboard.clearHistory()
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.4))
                }
            }

            if clipboard.items.isEmpty {
                Text("Kopiera text så dyker det upp här")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(clipboard.items) { item in
                            Button {
                                clipboard.pasteItem(item)
                            } label: {
                                HStack {
                                    Text(item.preview)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.85))
                                        .lineLimit(1)
                                    Spacer()
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.white.opacity(0.3))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.06))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 64)
            }
        }
    }

    private var dropTargetBinding: Binding<Bool> {
        Binding(
            get: { appState.fileShelfStore.isDropTargeted },
            set: { appState.fileShelfStore.isDropTargeted = $0 }
        )
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty else { return false }

        Task {
            var urls: [URL] = []
            for provider in fileProviders {
                if let url = await loadFileURL(from: provider) {
                    urls.append(url)
                }
            }
            if !urls.isEmpty {
                shelf.add(urls: urls)
            }
        }
        return true
    }

    private func loadFileURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let data = item as? Data {
                    continuation.resume(returning: URL(dataRepresentation: data, relativeTo: nil))
                } else if let text = item as? String {
                    continuation.resume(returning: URL(string: text))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

private struct FileShelfItemView: View {
    let item: ShelfFileItem
    @ObservedObject var shelf: FileShelfStore

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: shelf.icon(for: item))
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 28, height: 28)
            Text(item.displayName)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 72)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .onDrag {
            shelf.itemProvider(for: item)
        }
        .contextMenu {
            Button("Öppna") { shelf.open(item) }
            Button("Visa i Finder") { shelf.revealInFinder(item) }
            Divider()
            Button("Ta bort", role: .destructive) { shelf.remove(item) }
        }
        .onTapGesture(count: 2) {
            shelf.open(item)
        }
        .help(item.originalName)
    }
}
