import SwiftUI
import AppKit
import UniformTypeIdentifiers
import Quartz
import LaunchCore

/// Finds files for the bar: by name or by the words inside (the Mac's own Spotlight list), by walking through
/// folders, and an app's last files. Answers arrive a moment after the typing; the bar follows `$result`.
@MainActor
final class FileSearch: ObservableObject {
    /// What was asked: the typed text, and the app whose last files are shown (nil = the whole Mac).
    struct Ask: Equatable {
        var typed: String
        var app: String?
    }
    struct Result: Equatable {
        var ask: Ask
        var hits: [FileHit]
    }

    @Published private(set) var result: Result?
    private var asked: Ask?
    private var query: NSMetadataQuery?
    private var watching: [NSObjectProtocol] = []
    private var pending: DispatchWorkItem?
    private var folders: [String: Bool] = [:]

    /// The files for what was asked; nil = still searching.
    func answer(for ask: Ask) -> [FileHit]? { result?.ask == ask ? result?.hits : nil }

    func isFolder(_ path: String) -> Bool { folders[path] ?? false }

    func stop() {
        pending?.cancel()
        endQuery()
        asked = nil
    }

    /// Starts looking. nil = nothing to look for.
    func search(_ ask: Ask?) {
        guard ask != asked else { return }
        stop()
        asked = ask
        guard let ask else { return }
        if AppModel.isDemo { finish(ask, DemoFiles.hits(for: ask)); return }
        if let app = ask.app { lastFiles(of: app, ask: ask); return }
        switch FileQuery.parse(ask.typed) {
        case .path(let folder, let rest): walk(folder: folder, rest: rest, ask: ask)
        case .name(let text) where !text.isEmpty: spotlight(words: FileQuery.words(text), inside: false, ask: ask)
        case .inside(let text) where !text.isEmpty: spotlight(words: FileQuery.words(text), inside: true, ask: ask)
        default: break
        }
    }

    private func finish(_ ask: Ask, _ hits: [FileHit]) {
        guard ask == asked else { return }
        for h in hits { folders[h.path] = h.isFolder }
        result = Result(ask: ask, hits: hits)
    }

    // MARK: Spotlight

    private func spotlight(words: [String], inside: Bool, ask: Ask) {
        let work = DispatchWorkItem { [weak self] in self?.startQuery(words: words, inside: inside, ask: ask) }
        pending = work
        // A short breath, so every letter does not start a search of its own.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    private func startQuery(words: [String], inside: Bool, ask: Ask) {
        let q = NSMetadataQuery()
        let key = inside ? "kMDItemTextContent" : "kMDItemFSName"
        q.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: words.map {
            NSPredicate(format: "%K CONTAINS[cd] %@", key, $0)
        })
        q.searchScopes = [NSMetadataQueryLocalComputerScope]
        q.sortDescriptors = [NSSortDescriptor(key: "kMDItemLastUsedDate", ascending: false)]
        let take: () -> Void = { [weak self, weak q] in
            guard let self, let q, self.query === q else { return }
            q.disableUpdates()
            var hits: [FileHit] = []
            for i in 0..<min(q.resultCount, 1500) {
                guard let item = q.result(at: i) as? NSMetadataItem,
                      let path = item.value(forAttribute: NSMetadataItemPathKey) as? String else { continue }
                let tree = item.value(forAttribute: "kMDItemContentTypeTree") as? [String] ?? []
                let used = item.value(forAttribute: "kMDItemLastUsedDate") as? Date
                    ?? item.value(forAttribute: NSMetadataItemFSContentChangeDateKey) as? Date
                hits.append(FileHit(path: path, isFolder: tree.contains("public.folder") && !tree.contains("com.apple.package"), lastUsed: used))
            }
            self.endQuery()
            self.finish(ask, inside ? FileRanking.byUse(hits) : FileRanking.byName(hits, words: words))
        }
        watching.append(NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: q, queue: .main) { _ in
            MainActor.assumeIsolated { take() }
        })
        query = q
        q.start()
        // A very wide search is cut short: what was found by then is shown.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { take() }
    }

    private func endQuery() {
        query?.stop()
        query = nil
        watching.forEach(NotificationCenter.default.removeObserver)
        watching = []
    }

    // MARK: Walking through folders

    private func walk(folder: String, rest: String, ask: Ask) {
        let real = (folder as NSString).expandingTildeInPath
        Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            let base = URL(fileURLWithPath: real, isDirectory: true)
            let found = (try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey], options: [])) ?? []
            let entries = found.map { url -> FileHit in
                let v = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
                return FileHit(path: url.path, isFolder: v?.isDirectory == true && v?.isPackage != true)
            }
            let hits = FileRanking.inFolder(entries, rest: rest)
            await MainActor.run { self.finish(ask, hits) }
        }
    }

    // MARK: An app's last files

    private func lastFiles(of appPath: String, ask: Ask) {
        Task.detached(priority: .userInitiated) {
            var paths: [String] = []
            if let id = Bundle(path: appPath)?.bundleIdentifier {
                let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
                for name in RecentFiles.listNames(bundleID: id) {
                    let list = library.appendingPathComponent(RecentFiles.folder).appendingPathComponent(name)
                    if let data = try? Data(contentsOf: list) { paths = RecentFiles.paths(inList: data); break }
                }
            }
            let words = FileQuery.words(ask.typed).map(Match.plain)
            let hits = paths.filter { p in
                let name = Match.plain((p as NSString).lastPathComponent)
                return words.allSatisfy { name.contains($0) }
            }.prefix(AppModel.maxLines).map { p -> FileHit in
                var isDir: ObjCBool = false
                FileManager.default.fileExists(atPath: p, isDirectory: &isDir)
                return FileHit(path: p, isFolder: isDir.boolValue && !NSWorkspace.shared.isFilePackage(atPath: p))
            }
            await MainActor.run { self.finish(ask, Array(hits)) }
        }
    }
}

/// Invented files for the pictures in "How it works". Never the user's real files.
enum DemoFiles {
    static let all: [FileHit] = [
        FileHit(path: "/Users/alex/Documents/Travel/Lisbon trip plan.pages"),
        FileHit(path: "/Users/alex/Documents/Travel/Lisbon tickets.pdf"),
        FileHit(path: "/Users/alex/Documents/Travel/Lisbon", isFolder: true),
        FileHit(path: "/Users/alex/Pictures/Lisbon harbour.jpg"),
        FileHit(path: "/Users/alex/Documents/Budget/Lisbon costs.numbers"),
        FileHit(path: "/Users/alex/Documents/Recipes/Apple cake.pages"),
        FileHit(path: "/Users/alex/Documents/Recipes/Bread notes.txt"),
        FileHit(path: "/Users/alex/Documents/Letters/Letter to the club.pages"),
    ]

    static func hits(for ask: FileSearch.Ask) -> [FileHit] {
        if ask.app != nil { return Array(all.filter { $0.path.hasSuffix(".pages") }) }
        switch FileQuery.parse(ask.typed) {
        case .name(let text), .inside(let text):
            let words = FileQuery.words(text).map(Match.plain)
            return all.filter { h in words.allSatisfy { Match.plain(h.name).contains($0) } }
        case .path(let folder, let rest):
            let real = folder.replacingOccurrences(of: "~", with: "/Users/alex")
            let inside = all.filter { ($0.path as NSString).deletingLastPathComponent + "/" == real }
            return FileRanking.inFolder(inside, rest: rest)
        case nil: return []
        }
    }
}

extension Icons {
    /// A file's own icon; for a file that is not there (the invented ones in pictures) the icon of its kind.
    static func fileIcon(_ path: String, isFolder: Bool) -> NSImage {
        if FileManager.default.fileExists(atPath: path) { return icon(forFile: path) }
        if isFolder { return NSWorkspace.shared.icon(for: .folder) }
        let kind = UTType(filenameExtension: (path as NSString).pathExtension) ?? .data
        return NSWorkspace.shared.icon(for: kind)
    }
}

/// "Look at it": the Mac's Quick Look window for one file, without opening the file.
@MainActor
final class Looker: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    private var url: URL?
    private var closing: NSObjectProtocol?
    /// Called when the look ends.
    var onEnd: (() -> Void)?
    var isLooking: Bool { url != nil }

    func look(at path: String) {
        guard let panel = QLPreviewPanel.shared() else { return }
        url = URL(fileURLWithPath: path)
        NSApp.activate(ignoringOtherApps: true)
        panel.dataSource = self
        panel.delegate = self
        panel.makeKeyAndOrderFront(nil)
        panel.level = .popUpMenu + 1   // above the bar
        panel.reloadData()
        if closing == nil {
            closing = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: panel, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.url != nil else { return }
                    self.url = nil
                    self.onEnd?()
                }
            }
        }
    }

    func end() {
        guard url != nil else { return }
        url = nil
        QLPreviewPanel.shared()?.orderOut(nil)
    }

    nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { 1 }
    nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        MainActor.assumeIsolated { url as NSURL? }
    }
}
