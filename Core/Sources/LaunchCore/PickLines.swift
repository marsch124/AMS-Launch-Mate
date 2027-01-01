import Foundation

/// 0.50.1: small rules of the lists that are searched.
public enum PickLines {
    /// The choices of a list, never losing the one chosen now: when it is not among them, it goes at the end.
    public static func keeping(_ chosen: String?, in all: [String]) -> [String] {
        guard let chosen, !chosen.isEmpty, !all.contains(chosen) else { return all }
        return all + [chosen]
    }
}
