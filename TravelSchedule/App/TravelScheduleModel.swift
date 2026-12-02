import Foundation

enum TravelTab: Hashable, Sendable {
    case search
    case settings
}

enum Endpoint: String, Identifiable, Hashable, Sendable {
    case origin
    case destination

    var id: String { rawValue }
    var title: String { self == .origin ? "Откуда" : "Куда" }
}

enum AppPresentation: Identifiable, Sendable {
    case cityPicker(Endpoint)

    var id: String {
        switch self {
        case .cityPicker(let endpoint): "city-\(endpoint.id)"
        }
    }
}

enum TravelFailure: String, Identifiable, Sendable {
    case server
    case offline

    var id: String { rawValue }
    var title: String { self == .server ? "Ошибка сервера" : "Нет интернета" }
    var imageName: String { self == .server ? "ServerError" : "NoInternet" }
}

struct TravelPlace: Identifiable, Hashable, Sendable {
    let city: String
    let station: String
    let stationCode: String

    var id: String { stationCode }
    var title: String {
        if station.localizedCaseInsensitiveCompare(city) == .orderedSame
            || station.lowercased().hasPrefix(city.lowercased() + " (") {
            return station
        }
        return "\(city) (\(station))"
    }
}

struct TravelCity: Identifiable, Hashable, Sendable {
    let name: String
    let code: String
    let stations: [TravelStation]

    var id: String { code }
}

struct TravelStation: Identifiable, Hashable, Sendable {
    let name: String
    let code: String

    var id: String { code }
}

struct TravelRoute: Identifiable, Sendable {
    let id = UUID()
    let departure: String
    let arrival: String
    let carrier: String
    let carrierContacts: String?
    let carrierEmail: String?
    let carrierPhone: String?
    let carrierURL: String?
    let number: String
    let transport: String
    let duration: Int
    let date: String
    let hasTransfers: Bool
    let transferTitle: String?
    let departureWindow: DepartureWindow?
    var carrierCode: String? = nil
    var carrierLogoURL: URL? = nil

    static func logoURL(from value: String?) -> URL? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty,
              let url = URL(string: value.hasPrefix("//") ? "https:" + value : value),
              ["http", "https"].contains(url.scheme?.lowercased()),
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil else { return nil }
        return url
    }

    var carrierLogoName: String? { Self.logoName(for: carrier) }

    static func logoName(for carrier: String) -> String? {
        let name = carrier.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        if name.contains("ржд") || name.contains("rzd") { return "RZD" }
        if name.contains("фгк") || name.contains("fgk") || name.contains("federal freight") { return "FGK" }
        if name.contains("урал логист") || name.contains("ural logistic") { return "UralLogistics" }
        return nil
    }

    var durationText: String {
        let hours = duration / 60
        let minutes = duration % 60
        if hours == 0 { return "\(minutes) мин" }
        if minutes > 0 { return "\(hours) ч \(minutes) мин" }
        let suffix: String
        switch (hours % 100, hours % 10) {
        case (11...14, _): suffix = "часов"
        case (_, 1): suffix = "час"
        case (_, 2...4): suffix = "часа"
        default: suffix = "часов"
        }
        return "\(hours) \(suffix)"
    }
}

struct LocalScheduleTime: Sendable {
    let minutes: Int
    let text: String

    init?(_ value: String?, allowsEndOfDay: Bool = false) {
        guard let value else { return nil }
        let parts = value.split { $0 == "T" || $0 == " " }
        guard let time = parts.last else { return nil }
        let clock = time.prefix(5)
        let digits = clock.split(separator: ":")
        guard clock.count == 5, digits.count == 2, digits.allSatisfy({ $0.count == 2 }),
              let hour = Int(digits[0]), let minute = Int(digits[1]),
              (0..<60).contains(minute),
              (0..<24).contains(hour) || (allowsEndOfDay && hour == 24 && minute == 0) else { return nil }
        minutes = hour * 60 + minute
        text = String(clock)
    }
}

struct DepartureWindow: Sendable {
    let start: LocalScheduleTime?
    let end: LocalScheduleTime?
    let density: String?
    let coversFullDay: Bool

    var summary: String {
        let times: String
        switch (start, end) {
        case _ where coversFullDay: times = "Рейсы круглосуточно"
        case let (start?, end?): times = "Рейсы с \(start.text) до \(end.text)"
        case let (start?, nil): times = "Рейсы с \(start.text)"
        case let (nil, end?): times = "Рейсы до \(end.text)"
        case (nil, nil): times = "Интервальный рейс"
        }
        guard let density, !density.isEmpty else { return times }
        return "\(times) · \(density)"
    }

    func overlaps(_ period: DeparturePeriod) -> Bool {
        if coversFullDay { return true }
        let hours = period.hours
        let range = (hours.lowerBound * 60)..<(hours.upperBound * 60)
        switch (start?.minutes, end?.minutes) {
        case let (start?, end?) where start < end:
            return (start..<end).overlaps(range)
        case let (start?, end?) where start > end:
            return (start..<1440).overlaps(range) || (0..<end).overlaps(range)
        case let (start?, _):
            return range.contains(start)
        case let (nil, end?):
            return range.contains((end + 1439) % 1440)
        default:
            return false
        }
    }
}

enum DeparturePeriod: String, CaseIterable, Identifiable, Sendable {
    case morning = "Утро"
    case day = "День"
    case evening = "Вечер"
    case night = "Ночь"

    var id: String { rawValue }
    var hours: Range<Int> {
        switch self {
        case .morning: 6..<12
        case .day: 12..<18
        case .evening: 18..<24
        case .night: 0..<6
        }
    }
    var interval: String {
        switch self {
        case .morning: "06:00 - 12:00"
        case .day: "12:00 - 18:00"
        case .evening: "18:00 - 00:00"
        case .night: "00:00 - 06:00"
        }
    }
}

struct RouteFilters: Equatable, Sendable {
    var periods = Set<DeparturePeriod>()
    var transfers: Bool?

    var isActive: Bool { !periods.isEmpty || transfers != nil }

    func includes(_ route: TravelRoute) -> Bool {
        guard transfers != false || !route.hasTransfers else { return false }
        guard !periods.isEmpty else { return true }
        if let window = route.departureWindow { return periods.contains(where: window.overlaps) }
        guard let hour = Int(route.departure.prefix(2)) else { return false }
        return periods.contains { $0.hours.contains(hour) }
    }
}
