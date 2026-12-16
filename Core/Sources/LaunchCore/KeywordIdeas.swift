import Foundation

/// 0.35: when a snippet's keyword is taken, a few free ones close to it.
public enum KeywordIdeas {
    /// Keywords (without the group's signs) that are free for this snippet, nearest first.
    /// Free = what would be typed is not used by another snippet, does not start with another
    /// snippet's typed keyword (that one would fire first) and is not the start of one.
    public static func free(for snippet: Snippet, in library: Library, count: Int = 3) -> [String] {
        let k = snippet.keyword
        guard let first = k.first, count > 0 else { return [] }
        let others = library.activeSnippets.filter { $0.id != snippet.id }.compactMap { library.typedKeyword(of: $0) }
        let head = String(k.dropLast())
        let initials = snippet.name.lowercased()
            .split { !$0.isLetter && !$0.isNumber }.compactMap(\.first)

        var ideas = [String(first) + k]                       // xat → xxat
        ideas += initials.map { head + String($0) }           // xat, "Can we archive" → xac, xaw, xaa
        ideas += initials.map { String($0) + k }              // cxat
        ideas += "abcdefghijklmnopqrstuvwxyz".map { head + String($0) }

        var seen: Set<String> = [k]
        var result: [String] = []
        for idea in ideas where idea.count >= 2 && seen.insert(idea).inserted {
            var s = snippet
            s.keyword = idea
            guard let typed = library.typedKeyword(of: s) else { continue }
            if others.contains(where: { $0.hasPrefix(typed) || typed.hasPrefix($0) }) { continue }
            result.append(idea)
            if result.count == count { break }
        }
        return result
    }
}
