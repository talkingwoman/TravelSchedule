import Foundation

enum CarrierContactParser {
    private static let detector = try? NSDataDetector(types:
        NSTextCheckingResult.CheckingType.phoneNumber.rawValue | NSTextCheckingResult.CheckingType.link.rawValue
    )

    static func contacts(email: String?, phone: String?, website: String?, text: String?) -> [CarrierContact] {
        var email = email
        var phone = phone
        if email == nil || phone == nil, let text, let detector {
            for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                email = email ?? emailAddress(from: match)
                phone = phone ?? phoneNumber(from: match, in: text)
                if email != nil, phone != nil { break }
            }
        }

        var contacts = [
            CarrierContact("E-mail", value: email, makeURL: CarrierLink.email),
            CarrierContact("Телефон", value: phone, makeURL: CarrierLink.phone)
        ]
        if let website {
            contacts.append(CarrierContact("Сайт", value: website, makeURL: CarrierLink.website))
        }
        return contacts
    }

    static func plainText(_ value: String) -> String {
        value
            .replacingOccurrences(of: "(?i)<br\\s*/?>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    }

    private static func emailAddress(from match: NSTextCheckingResult) -> String? {
        guard let url = match.url, url.scheme == "mailto",
              let address = URLComponents(url: url, resolvingAgainstBaseURL: false)?.path,
              CarrierLink.email(address) != nil else { return nil }
        return address
    }

    private static func phoneNumber(from match: NSTextCheckingResult, in text: String) -> String? {
        guard match.resultType == .phoneNumber, let range = Range(match.range, in: text) else { return nil }
        let number = String(text[range])
        guard (10...15).contains(number.filter(\.isNumber).count), CarrierLink.phone(number) != nil else { return nil }
        return number
    }
}
