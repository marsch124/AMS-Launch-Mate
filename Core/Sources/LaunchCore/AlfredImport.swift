import Foundation

/// Brings snippets and simple "open this page / file" workflows over from the Alfred app.
public enum AlfredImport {
    public struct Found: Equatable {
        public var groups: [SnippetGroup]
        public var snippets: [Snippet]
        public var links: [Link]
        /// Names of workflows not brought over, sorted.
        public var skipped: [String]
        public init(groups: [SnippetGroup] = [], snippets: [Snippet] = [], links: [Link] = [], skipped: [String] = []) {
            self.groups = groups; self.snippets = snippets; self.links = links; self.skipped = skipped
        }
    }

    public struct Counts: Equatable {
        public var groups: Int
        public var snippets: Int
        public var links: Int
        public init(groups: Int = 0, snippets: Int = 0, links: Int = 0) {
            self.groups = groups; self.snippets = snippets; self.links = links
        }
    }

    // MARK: Snippets

    /// nil when the data is not an Alfred snippet file.
    public static func snippet(json: Data, groupID: String) -> Snippet? {
        guard let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              let body = root["alfredsnippet"] as? [String: Any],
              let uid = body["uid"] as? String, !uid.isEmpty else { return nil }
        let text = fixClipboard(body["snippet"] as? String ?? "")
        let name = body["name"] as? String ?? ""
        let keyword = body["keyword"] as? String ?? ""
        let dontAuto = (body["dontautoexpand"] as? Bool) ?? false
        return Snippet(id: "alfred-" + uid, groupID: groupID, name: name, keyword: keyword, text: text, auto: !dontAuto)
    }

    /// "{clipboard:3}" becomes "{clipboard}".
    private static func fixClipboard(_ text: String) -> String {
        text.replacingOccurrences(of: #"\{clipboard:\d+\}"#, with: "{clipboard}", options: .regularExpression)
    }

    public static func affixes(infoPlist: Data?) -> (prefix: String, suffix: String) {
        guard let data = infoPlist, let dict = plist(data) else { return ("", "") }
        return (dict["snippetkeywordprefix"] as? String ?? "", dict["snippetkeywordsuffix"] as? String ?? "")
    }

    // MARK: Workflows

    private static func plist(_ data: Data) -> [String: Any]? {
        (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
    }

    public static func workflowName(_ plist: Data) -> String? {
        guard let name = self.plist(plist)?["name"] as? String, !name.isEmpty else { return nil }
        return name
    }

    public static func links(workflowPlist: Data, folderName: String) -> [Link] {
        guard let root = plist(workflowPlist) else { return [] }
        let objects = root["objects"] as? [[String: Any]] ?? []
        let connections = root["connections"] as? [String: Any] ?? [:]
        let workflowTitle = root["name"] as? String ?? ""
        var byUID: [String: [String: Any]] = [:]
        for o in objects { if let uid = o["uid"] as? String { byUID[uid] = o } }

        var result: [Link] = []
        for o in objects {
            guard o["type"] as? String == "alfred.workflow.input.keyword",
                  let uid = o["uid"] as? String,
                  let config = o["config"] as? [String: Any] else { continue }
            let argType = (config["argumenttype"] as? Int) ?? (config["argumenttype"] as? NSNumber)?.intValue ?? -1
            guard argType == 2 else { continue }
            let keyword = config["keyword"] as? String ?? ""
            let title = (config["text"] as? String) ?? ""
            let baseName = title.isEmpty ? workflowTitle : title
            let targets = connections[uid] as? [[String: Any]] ?? []
            for t in targets {
                guard let dest = t["destinationuid"] as? String, let d = byUID[dest],
                      let dconf = d["config"] as? [String: Any] else { continue }
                switch d["type"] as? String {
                case "alfred.workflow.action.openurl":
                    let url = dconf["url"] as? String ?? ""
                    guard !url.isEmpty, !url.contains("{query}"), !url.contains("{var:") else { continue }
                    result.append(Link(id: "alfred-link-\(folderName)-\(uid)", name: baseName, keyword: keyword, target: url))
                case "alfred.workflow.action.launchfiles":
                    let paths = (dconf["paths"] as? [String] ?? []).filter { !$0.isEmpty }
                    for (i, p) in paths.enumerated() {
                        let suffix = paths.count > 1 ? "-\(i)" : ""
                        let last = (p as NSString).lastPathComponent
                        let name = !title.isEmpty ? title : (last.isEmpty ? p : last)
                        result.append(Link(id: "alfred-link-\(folderName)-\(uid)\(suffix)", name: name, keyword: keyword, target: p))
                    }
                default: continue
                }
            }
        }
        return result
    }

    // MARK: Reading the preferences folder

    /// Keywords that are plain letters, with nothing to type first, would fire inside ordinary words
    /// ("ad" at the start of "address"). Alfred only expands by itself when that is switched on, so such a
    /// group starts switched off here: its snippets are found in the bar, and it can be switched on after
    /// it got a sign to type first.
    public static func startsOff(prefix: String, snippets: [Snippet]) -> Bool {
        prefix.isEmpty && snippets.contains { $0.auto && ($0.keyword.first.map { $0.isLetter || $0.isNumber } ?? false) }
    }

    public static func read(preferences folder: URL, includeEmoji: Bool) -> Found {
        let fm = FileManager.default
        var found = Found()
        func sub(_ url: URL) -> [URL] {
            (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
        }
        func isDir(_ url: URL) -> Bool { (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }

        var used: [String] = []
        for dir in sub(folder.appendingPathComponent("snippets")) where isDir(dir) {
            let name = dir.lastPathComponent
            if !includeEmoji && name == "Emoji Pack" { continue }
            let gid = "alfred-group-" + name
            let aff = affixes(infoPlist: try? Data(contentsOf: dir.appendingPathComponent("info.plist")))
            let colour = GroupColour.next(after: used)
            used.append(colour)
            found.groups.append(SnippetGroup(id: gid, name: name, colour: colour, prefix: aff.prefix, suffix: aff.suffix, isOn: true))
            for file in sub(dir) where file.pathExtension.lowercased() == "json" {
                guard let data = try? Data(contentsOf: file), let s = snippet(json: data, groupID: gid) else { continue }
                found.snippets.append(s)
            }
            if startsOff(prefix: aff.prefix, snippets: found.snippets.filter { $0.groupID == gid }) {
                found.groups[found.groups.count - 1].isOn = false
            }
        }

        for dir in sub(folder.appendingPathComponent("workflows")) where isDir(dir) {
            guard let data = try? Data(contentsOf: dir.appendingPathComponent("info.plist")) else { continue }
            let folderName = dir.lastPathComponent
            let made = links(workflowPlist: data, folderName: folderName)
            if made.isEmpty { found.skipped.append(workflowName(data) ?? folderName) } else { found.links.append(contentsOf: made) }
        }

        func less(_ a: String, _ b: String) -> Bool { a.compare(b, options: .caseInsensitive) == .orderedAscending }
        found.groups.sort { less($0.name, $1.name) }
        found.snippets.sort { less($0.name, $1.name) }
        found.links.sort { less($0.name, $1.name) }
        found.skipped.sort(by: less)
        return found
    }

    // MARK: Merging

    public static func merge(_ found: Found, into library: Library) -> (library: Library, added: Counts) {
        var lib = library
        var added = Counts()
        var groupIDs = Set(lib.groups.map(\.id))
        var snippetIDs = Set(lib.snippets.map(\.id))
        var linkIDs = Set(lib.links.map(\.id))
        var used = lib.groups.map(\.colour)
        for var g in found.groups where !groupIDs.contains(g.id) {
            g.colour = GroupColour.next(after: used)
            used.append(g.colour)
            groupIDs.insert(g.id)
            lib.groups.append(g)
            added.groups += 1
        }
        for s in found.snippets where !snippetIDs.contains(s.id) {
            snippetIDs.insert(s.id)
            lib.snippets.append(s)
            added.snippets += 1
        }
        for l in found.links where !linkIDs.contains(l.id) {
            linkIDs.insert(l.id)
            lib.links.append(l)
            added.links += 1
        }
        return (lib, added)
    }
}
