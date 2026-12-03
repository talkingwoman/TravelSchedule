import Foundation

enum CarrierLink {
    static func website(_ value: String) -> URL? {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        let address = value.contains(":") ? value : "https://" + value
        guard let url = URL(string: address),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, host.contains("."),
              url.user == nil, url.password == nil else { return nil }
        return url
    }

    static func email(_ value: String) -> URL? {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."),
              value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = value
        return components.url
    }

    static func phone(_ value: String) -> URL? {
        let allowed = CharacterSet(charactersIn: "+0123456789 ()-.")
        guard value.rangeOfCharacter(from: allowed.inverted) == nil else { return nil }
        let number = value.filter { "+0123456789".contains($0) }
        guard number.contains(where: { $0.isNumber }),
              !number.dropFirst().contains("+") else { return nil }
        return URL(string: "tel:" + number)
    }
}
