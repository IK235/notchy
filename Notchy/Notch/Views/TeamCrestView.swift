import AppKit
import SwiftUI
import WebKit

@MainActor
final class TeamCrestCache {
    static let shared = TeamCrestCache()

    private let cache = NSCache<NSString, NSImage>()
    private var inFlight: [URL: Task<NSImage?, Never>] = [:]

    func image(for url: URL, size: CGFloat = 32) async -> NSImage? {
        let key = url.absoluteString as NSString
        if let cached = cache.object(forKey: key) { return cached }

        if let existing = inFlight[url] {
            return await existing.value
        }

        let task = Task<NSImage?, Never> {
            await Self.load(url: url, size: size)
        }
        inFlight[url] = task
        let image = await task.value
        inFlight[url] = nil
        if let image {
            cache.setObject(image, forKey: key)
        }
        return image
    }

    private static func load(url: URL, size: CGFloat) async -> NSImage? {
        if url.pathExtension.lowercased() == "svg" {
            return await SVGCrestRasterizer.shared.rasterize(url: url, size: size)
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return NSImage(data: data)
        } catch {
            return nil
        }
    }
}

@MainActor
private final class SVGCrestRasterizer: NSObject, WKNavigationDelegate {
    static let shared = SVGCrestRasterizer()

    private var continuations: [ObjectIdentifier: CheckedContinuation<NSImage?, Never>] = [:]
    private var activeWebViews: [ObjectIdentifier: WKWebView] = [:]

    func rasterize(url: URL, size: CGFloat) async -> NSImage? {
        await withCheckedContinuation { continuation in
            let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: size * 2, height: size * 2))
            webView.navigationDelegate = self

            let id = ObjectIdentifier(webView)
            activeWebViews[id] = webView
            continuations[id] = continuation

            let html = """
            <html><head><meta name="viewport" content="width=\(Int(size * 2))">
            <style>html,body{margin:0;padding:0;background:transparent;height:100%;display:flex;align-items:center;justify-content:center}
            img{max-width:100%;max-height:100%;object-fit:contain}</style></head>
            <body><img src="\(url.absoluteString)" alt=""></body></html>
            """
            webView.loadHTMLString(html, baseURL: url.deletingLastPathComponent())
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finish(webView: webView)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(webView: webView, image: nil)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        finish(webView: webView, image: nil)
    }

    private func finish(webView: WKWebView, image: NSImage? = nil) {
        let id = ObjectIdentifier(webView)
        guard let continuation = continuations.removeValue(forKey: id) else { return }
        defer { activeWebViews.removeValue(forKey: id) }

        if let image {
            continuation.resume(returning: image)
            return
        }

        let config = WKSnapshotConfiguration()
        config.rect = webView.bounds
        webView.takeSnapshot(with: config) { snapshot, _ in
            Task { @MainActor in
                continuation.resume(returning: snapshot)
            }
        }
    }
}

struct TeamCrestView: View {
    let url: URL?
    var size: CGFloat = 16
    var cornerRadius: CGFloat = 3

    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .overlay {
                        Image(systemName: "shield.fill")
                            .font(.system(size: size * 0.45, weight: .medium))
                            .foregroundStyle(.white.opacity(0.25))
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: url) {
            guard let url else {
                image = nil
                return
            }
            image = await TeamCrestCache.shared.image(for: url, size: size)
        }
    }
}
