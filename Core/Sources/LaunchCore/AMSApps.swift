import Foundation

/// The group "AMS apps": one snippet per AMS app on this Mac. Typing "ams" + two letters ("amsdm") types
/// "AMS Deck Mate"; typing "AMS" in the bar lists them all. A new "AMS …" app gets its line by itself.
public enum AMSApps {
    public static let groupID = "ams-apps"
    public static let typedPrefix = "ams"

    public static func snippetID(for name: String) -> String {
        "ams-app-" + name.dropFirst(4).lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "-")
    }

    /// Two letters from the name, the first free one of: first letters of the two words, then the nearest alternatives.
    /// Always two letters, so no keyword is the beginning of another one.
    public static func keyword(for name: String, taken: Set<String>) -> String? {
        let words = name.dropFirst(4).lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(Array.init)
        guard let w1 = words.first, !w1.isEmpty else { return nil }
        let w2 = words.count > 1 ? words[1] : []
        var candidates: [String] = []
        func add(_ a: [Character], _ i: Int, _ b: [Character], _ j: Int) {
            guard i < a.count, j < b.count else { return }
            candidates.append(String([a[i], b[j]]))
        }
        if w2.isEmpty { add(w1, 0, w1, 1) }
        add(w1, 0, w2, 0); add(w1, 0, w2, 1); add(w1, 1, w2, 0); add(w1, 0, w1, 1); add(w1, 0, w2, 2); add(w1, 1, w2, 1)
        let all = words.flatMap { $0 }
        for a in all { for b in all { candidates.append(String([a, b])) } }
        return candidates.first { !taken.contains(typedPrefix + $0) }
    }

    /// Makes the group and a snippet for each name that has none. Never brings back what was removed,
    /// never changes what was edited. Returns true when something was added.
    @discardableResult
    public static func sync(_ lib: inout Library, appNames: [String]) -> Bool {
        let before = lib
        let names = appNames.filter { $0.hasPrefix("AMS ") && !$0.contains("(") && $0.count > 4 }
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        guard !names.isEmpty || lib.group(groupID) != nil else { return false }

        if lib.group(groupID) == nil {
            lib.groups.append(SnippetGroup(id: groupID, name: "AMS apps", colour: "red", prefix: typedPrefix))
        }
        guard let g = lib.group(groupID), g.removedAt == nil else { return lib != before }
        if g.prefix.isEmpty, let i = lib.groups.firstIndex(where: { $0.id == groupID }) { lib.groups[i].prefix = typedPrefix }

        func takenKeywords() -> Set<String> {
            Set(lib.activeSnippets.compactMap { lib.typedKeyword(of: $0) })
        }
        // Lines from before keywords existed (bar only, no keyword): give them one.
        for i in lib.snippets.indices where lib.snippets[i].groupID == groupID && lib.snippets[i].removedAt == nil
            && lib.snippets[i].keyword.isEmpty && !lib.snippets[i].auto {
            if let k = keyword(for: lib.snippets[i].name, taken: takenKeywords()) {
                lib.snippets[i].keyword = k; lib.snippets[i].auto = true
            }
        }
        for name in names {
            let id = snippetID(for: name)
            if lib.snippets.contains(where: { $0.id == id }) { continue }   // there, or removed on purpose
            guard let k = keyword(for: name, taken: takenKeywords()) else { continue }
            lib.snippets.append(Snippet(id: id, groupID: groupID, name: name, keyword: k, text: name, auto: true))
        }
        return lib != before
    }
}
