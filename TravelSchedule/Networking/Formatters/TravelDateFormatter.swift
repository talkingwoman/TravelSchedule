import Foundation

struct TravelDateFormatter {
    private enum Constants {
        static let inputDateFormat = "yyyy-MM-dd"
        static let displayDateFormat = "d MMMM"
        static let localeIdentifier = "ru_RU"
        static let datePrefixLength = 10
    }

    private let input = makeFormatter(format: Constants.inputDateFormat)
    private let display = makeFormatter(format: Constants.displayDateFormat)

    func day(from value: String?) -> Date? {
        guard let value else { return nil }
        return input.date(from: String(value.prefix(Constants.datePrefixLength)))
    }

    func formattedDay(_ value: String?) -> String {
        guard let day = day(from: value) else { return "" }
        return display.string(from: day)
    }

    private static func makeFormatter(format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Constants.localeIdentifier)
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = format
        return formatter
    }
}
