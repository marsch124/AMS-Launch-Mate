import Foundation

/// The file the user's Macs share (it sits in a folder iCloud carries). Each Mac also keeps its own copy
/// (`LibraryStore`); this file is only ever read, joined record by record, and written back.
/// The rules: never write over a file that is there but cannot be read; never write a library that holds
/// nothing; never write a file a newer version of the app wrote.
public struct SharedFile {
    public static let name = "launch-mate.json"

    public let url: URL
    public init(folder: URL) { url = folder.appendingPathComponent(Self.name) }

    /// What a look at the shared file finds.
    public enum Found: Equatable {
        /// No file (and no sign that iCloud still has to bring one).
        case absent
        /// A file is known but its content is not on this Mac yet, or cannot be read right now.
        case waiting
        /// There, readable, but not a library. Its bytes come along so they can be kept.
        case damaged(Data)
        /// Written by a newer version of the app.
        case newer
        case read(Library)
    }

    public enum Outcome: Equatable {
        /// The shared file was written; this is what it now holds (and what the Mac should hold).
        case written(Library)
        /// Nothing new to write; this is what the file holds, joined with this Mac's things.
        case same(Library)
        /// The file is there but cannot be read now: nothing written.
        case waiting
        case damaged
        case newer
        /// No shared file, and this Mac has nothing of its own: nothing written.
        case nothingToShare
        case failed(String)
    }

    private struct FormatOnly: Decodable { let format: Int? }

    private var fm: FileManager { .default }

    /// iCloud's old-style stand-in for a file that is not on this Mac (".launch-mate.json.icloud").
    var standIn: URL { url.deletingLastPathComponent().appendingPathComponent("." + url.lastPathComponent + ".icloud") }

    public func look() -> Found {
        guard fm.fileExists(atPath: url.path) else {
            if fm.fileExists(atPath: standIn.path) {
                try? fm.startDownloadingUbiquitousItem(at: url)
                return .waiting
            }
            return .absent
        }
        // There by name, but iCloud still has to bring the content (or a newer version of it).
        if let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus,
           status != .current {
            try? fm.startDownloadingUbiquitousItem(at: url)
            return .waiting
        }
        guard let raw = try? Data(contentsOf: url) else { return .waiting }
        return Self.read(raw)
    }

    /// What some bytes are. Empty = no file yet (iCloud makes a file before it fills it).
    public static func read(_ raw: Data) -> Found {
        if raw.isEmpty { return .absent }
        if let f = try? JSONDecoder().decode(FormatOnly.self, from: raw), (f.format ?? 1) > Library.currentFormat { return .newer }
        guard let lib = try? Library.decode(raw), !lib.groups.isEmpty else { return .damaged(raw) }
        return .read(lib)
    }

    /// Joins this Mac's things with the shared file and writes the result, if anything is new.
    /// `overDamaged`: the user chose to go on with this Mac's copy; the unreadable bytes are first kept in `park`.
    public func write(_ mine: Library, overDamaged: Bool = false, park: URL? = nil) -> Outcome {
        var joined = mine
        var before: Data?
        switch look() {
        case .waiting: return .waiting
        case .newer: return .newer
        case .damaged(let raw):
            guard overDamaged, let park else { return .damaged }
            do {
                try fm.createDirectory(at: park, withIntermediateDirectories: true)
                let name = "unreadable-shared-\(Self.mark(raw)).json"
                let to = park.appendingPathComponent(name)
                if !fm.fileExists(atPath: to.path) { try raw.write(to: to, options: .atomic) }
            } catch { return .failed(error.localizedDescription) }
        case .absent:
            if mine.holdsNothing { return .nothingToShare }
        case .read(let shared):
            joined = Library.merged(base: shared, with: mine)
            before = try? shared.encoded()
        }
        joined.format = max(joined.format, Library.currentFormat)
        do {
            // Through the file's own form, so what the Mac holds afterwards is exactly what the file says
            // (dates to the thousandth of a second) and the next look finds nothing to write.
            let data = try joined.encoded()
            let settled = try Library.decode(data)
            if data == before { return .same(settled) }
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return .written(settled)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// A short mark of some bytes, so the same unreadable file is kept once, not again and again.
    static func mark(_ data: Data) -> String {
        var h: UInt64 = 0xcbf29ce484222325
        for b in data { h = (h ^ UInt64(b)) &* 0x100000001b3 }
        return String(h, radix: 16)
    }
}
