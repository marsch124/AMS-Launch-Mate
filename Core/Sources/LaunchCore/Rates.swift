import Foundation

public enum Rates {
    /// Parses the European Central Bank's daily file: units of each currency per 1 EUR, with "EUR": 1 added.
    /// Empty when the data is not that file.
    public static func parse(ecbXML: Data) -> [String: Double] {
        let delegate = ECBDelegate()
        let parser = XMLParser(data: ecbXML)
        parser.delegate = delegate
        _ = parser.parse()
        if delegate.rates.isEmpty { return [:] }
        var out = delegate.rates
        out["EUR"] = 1
        return out
    }
}

private final class ECBDelegate: NSObject, XMLParserDelegate {
    var rates: [String: Double] = [:]
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        guard elementName == "Cube",
              let code = attributeDict["currency"], let r = attributeDict["rate"],
              let v = Double(r), v > 0, code.count == 3 else { return }
        rates[code.uppercased()] = v
    }
}
