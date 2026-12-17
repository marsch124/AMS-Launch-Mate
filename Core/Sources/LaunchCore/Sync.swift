import Foundation

// Two Macs share one file; the files are merged record by record. Every record carries `changedAt`;
// the newer one wins, and a removed record (removedAt set) is just a record with a newer stamp.

public protocol SyncRecord: Codable, Equatable, Identifiable where ID == String {
    var changedAt: Date? { get set }
}

extension SnippetGroup: SyncRecord {}
extension Snippet: SyncRecord {}
extension Link: SyncRecord {}
extension ShortName: SyncRecord {}
extension WebSearch: SyncRecord {}

enum SyncMerge {
    static func canonical<R: SyncRecord>(_ r: R) -> String {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(Stamp.text(date))
        }
        return (try? e.encode(r)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    /// True when `a` should win over `b`.
    static func wins<R: SyncRecord>(_ a: R, over b: R) -> Bool {
        let ta = a.changedAt ?? .distantPast, tb = b.changedAt ?? .distantPast
        if ta != tb { return ta > tb }
        return canonical(a) > canonical(b)
    }

    static func merge<R: SyncRecord>(_ base: [R], _ other: [R]) -> [R] {
        var otherByID: [String: R] = [:]
        for r in other where otherByID[r.id] == nil { otherByID[r.id] = r }
        var seen = Set<String>()
        var result: [R] = []
        for r in base {
            guard seen.insert(r.id).inserted else { continue }
            if let o = otherByID[r.id], wins(o, over: r) { result.append(o) } else { result.append(r) }
        }
        for r in other where seen.insert(r.id).inserted { result.append(r) }
        return result
    }

    static func stamp<R: SyncRecord>(_ new: [R], old: [R], now: Date) -> [R] {
        var oldByID: [String: R] = [:]
        for r in old where oldByID[r.id] == nil { oldByID[r.id] = r }
        return new.map { r in
            var r = r
            if let o = oldByID[r.id] {
                var a = r, b = o
                a.changedAt = nil; b.changedAt = nil
                if a != b { r.changedAt = now }
            } else {
                r.changedAt = now
            }
            return r
        }
    }
}

extension Library {
    /// Marks what changed since `old` (new or different records, the off-apps list) with `now`; the rest keeps its stamp.
    public func stamped(after old: Library, now: Date = Date()) -> Library {
        var l = self
        l.groups = SyncMerge.stamp(groups, old: old.groups, now: now)
        l.snippets = SyncMerge.stamp(snippets, old: old.snippets, now: now)
        l.links = SyncMerge.stamp(links, old: old.links, now: now)
        l.shortNames = SyncMerge.stamp(shortNames, old: old.shortNames, now: now)
        l.searches = SyncMerge.stamp(searches, old: old.searches, now: now)
        l.keys = SyncMerge.stamp(keys, old: old.keys, now: now)
        l.desks = SyncMerge.stamp(desks, old: old.desks, now: now)
        l.plans = SyncMerge.stamp(plans, old: old.plans, now: now)
        l.stepChoices = SyncMerge.stamp(stepChoices, old: old.stepChoices, now: now)
        if offApps != old.offApps { l.offAppsChangedAt = now }
        return l
    }

    /// Joins two copies of the library. Same result whichever is the base, except for the order (which follows base).
    public static func merged(base: Library, with other: Library) -> Library {
        var r = base
        r.groups = SyncMerge.merge(base.groups, other.groups)
        r.snippets = SyncMerge.merge(base.snippets, other.snippets)
        r.links = SyncMerge.merge(base.links, other.links)
        r.shortNames = SyncMerge.merge(base.shortNames, other.shortNames)
        r.searches = SyncMerge.merge(base.searches, other.searches)
        r.keys = SyncMerge.merge(base.keys, other.keys)
        r.desks = SyncMerge.merge(base.desks, other.desks)
        r.plans = SyncMerge.merge(base.plans, other.plans)
        r.stepChoices = SyncMerge.merge(base.stepChoices, other.stepChoices)
        let ta = base.offAppsChangedAt ?? .distantPast, tb = other.offAppsChangedAt ?? .distantPast
        if ta > tb { r.offApps = base.offApps }
        else if tb > ta { r.offApps = other.offApps }
        else {
            var seen = Set<String>()
            r.offApps = (base.offApps + other.offApps).filter { seen.insert($0).inserted }
        }
        if let a = base.offAppsChangedAt, let b = other.offAppsChangedAt { r.offAppsChangedAt = max(a, b) }
        else { r.offAppsChangedAt = base.offAppsChangedAt ?? other.offAppsChangedAt }
        r.format = max(base.format, other.format)
        return r
    }

    /// True when the library is still what a first start gives (ignoring the file format number).
    public var holdsNothing: Bool {
        var a = self, b = Library.starter()
        a.format = 0; b.format = 0
        return a == b
    }
}
