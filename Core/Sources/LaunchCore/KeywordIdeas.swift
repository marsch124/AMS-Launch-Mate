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

    /// 0.36: two keywords where one is the start of the other. The shorter fires first while typing,
    /// so the longer can never fire.
    public struct Shadow: Equatable {
        /// The other snippet's name and what is typed for it.
        public let name: String
        public let typed: String
        /// true = this snippet's keyword is the longer one (it can never fire);
        /// false = it is the shorter one (the other could never fire).
        public let mineIsLonger: Bool
    }

    /// Only snippets that expand while typing count on both sides. Equal keywords are not this rule's business.
    public static func shadow(of snippet: Snippet, in library: Library) -> Shadow? {
        guard snippet.auto, let typed = library.typedKeyword(of: snippet) else { return nil }
        var blocksOther: Shadow?
        for other in library.activeSnippets where other.id != snippet.id && other.auto {
            guard let o = library.typedKeyword(of: other), o != typed else { continue }
            if typed.hasPrefix(o) { return Shadow(name: other.name, typed: o, mineIsLonger: true) }
            if blocksOther == nil, o.hasPrefix(typed) { blocksOther = Shadow(name: other.name, typed: o, mineIsLonger: false) }
        }
        return blocksOther
    }
}
