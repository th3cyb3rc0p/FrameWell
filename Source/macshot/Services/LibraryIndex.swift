// Framewell additions, 2026-12-15. GPL-3.0.
import Foundation
import CoreGraphics

/// The library only saves user-entered labels and favorites. OCR belongs to a
/// particular flattened revision, stays in memory, and is purged on close.
final class LibraryIndex {
    enum Filter: Int, CaseIterable {
        case all, favorites, edited
        var title: String {
            switch self {
            case .all: return "All captures"
            case .favorites: return "Favorites"
            case .edited: return "Edited"
            }
        }
    }
    private let defaults: UserDefaults
    private var favorites: Set<String>
    private var labels: [String:String]
    private var recognized: [URL:String] = [:]
    private var failed = Set<URL>()
    private var active: URL?
    private var queue: [URL] = []
    private var live = Set<URL>()
    private var session = UUID()
    var onProgress: (() -> Void)?
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy · HH:mm:ss"
        return f
    }()
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        favorites = Set(defaults.stringArray(forKey: "FramewellFavorites") ?? [])
        labels = defaults.dictionary(forKey: "FramewellLabels") as? [String:String] ?? [:]
    }
    func prune(_ ids: Set<String>) {
        let old = favorites.count + labels.count
        favorites.formIntersection(ids)
        labels = labels.filter { ids.contains($0.key) }
        if old != favorites.count + labels.count { persist() }
    }
    func isFavorite(_ id: String) -> Bool { favorites.contains(id) }
    func toggle(_ ids: [String]) {
        if ids.allSatisfy(isFavorite) { favorites.subtract(ids) } else { favorites.formUnion(ids) }
        persist()
    }
    func rename(_ id: String, _ value: String) {
        let name = String(value.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120))
        labels[id] = name.isEmpty ? nil : name
        persist()
    }
    private func persist() {
        defaults.set(Array(favorites), forKey: "FramewellFavorites")
        defaults.set(labels, forKey: "FramewellLabels")
    }
    func title(_ entry: HistoryEntry) -> String {
        labels[entry.id] ?? "Capture · " + Self.formatter.string(from: entry.timestamp)
    }
    func includes(_ entry: HistoryEntry, filter: Filter) -> Bool {
        switch filter {
        case .all: return true
        case .favorites: return isFavorite(entry.id)
        case .edited: return entry.hasAnnotations || entry.lastEditedAt != nil
        }
    }
    func matches(_ entry: HistoryEntry, url: URL, query: String) -> Bool {
        let tokens = query.split(whereSeparator: \.isWhitespace)
        if tokens.isEmpty { return true }
        let text = [title(entry),Self.formatter.string(from: entry.timestamp),
                    "\(entry.pixelWidth)x\(entry.pixelHeight)",recognized[url] ?? ""].joined(separator: " ")
        return tokens.allSatisfy { text.localizedStandardContains(String($0)) }
    }
    var pending: Int { queue.count + (active == nil ? 0 : 1) }
    var failures: Int { failed.count }
    func text(_ url: URL) -> String? { recognized[url] }
    func clear() {
        session = UUID()
        active = nil
        queue = []
        recognized = [:]
        failed = []
        live = []
    }
    func sync(urls: [URL], requested: [URL]) {
        live = Set(urls)
        recognized = recognized.filter { live.contains($0.key) }
        failed.formIntersection(live)
        queue = requested.filter { live.contains($0) && $0 != active && recognized[$0] == nil && !failed.contains($0) }
        advance()
    }
    func index(_ text: String?, at url: URL) {
        guard live.contains(url) else { return }
        if let text { recognized[url] = text } else { failed.insert(url) }
    }
    private func advance() {
        guard active == nil, !queue.isEmpty else { return }
        let url = queue.removeFirst()
        active = url
        let token = session
        Task { [weak self] in
            let pixels = try? await MediaExportIO.perform {
                HistoryImageSnapshot.preview(at: [url], maximumPixels: 3500)
            }
            guard self?.session == token else { return }
            let result: String?
            if let pixels {
                result = await withCheckedContinuation { continuation in
                    VisionOCR.performTextRecognition(cgImage: pixels) { lines, error in
                        continuation.resume(returning: error == nil ? lines.map(\.text).joined(separator: "\n") : nil)
                    }
                }
            } else { result = nil }
            guard let self, self.session == token else { return }
            self.active = nil
            self.index(result, at: url)
            self.advance()
            self.onProgress?()
        }
    }
}

