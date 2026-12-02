import Foundation
import OpenAPIRuntime

actor TravelResponseMapper {
    func cities(from response: StationsList) throws -> [TravelCity] {
        var cities: [TravelCity] = []
        for country in response.countries ?? [] {
            for region in country.regions ?? [] {
                for settlement in region.settlements ?? [] {
                    try Task.checkCancellation()
                    guard let name = settlement.title,
                          let code = settlement.codes?.yandex_code else { continue }
                    let stations = try (settlement.stations ?? []).compactMap { station -> TravelStation? in
                        try Task.checkCancellation()
                        guard let name = station.title,
                              let code = station.codes?.yandex_code ?? station.code else { return nil }
                        return TravelStation(name: name, code: code)
                    }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                    guard !stations.isEmpty else { continue }
                    cities.append(TravelCity(name: name, code: code, stations: stations))
                }
            }
        }
        try Task.checkCancellation()
        return cities.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func routes(from response: Routes) throws -> [TravelRoute] {
        let inputDate = Self.dateFormatter("yyyy-MM-dd")
        let displayDate = Self.dateFormatter("d MMMM")
        var routes = try (response.segments ?? []).map { segment in
            try Task.checkCancellation()
            let thread = segment.thread ?? segment.details?.lazy.compactMap(\.thread).first
            let transfers = segment.transfers?.compactMap(\.title).joined(separator: ", ")
            let seconds = segment.duration ?? segment.details?.reduce(0) { $0 + ($1.duration ?? 0) }
            return makeRoute(
                thread: thread,
                departure: LocalScheduleTime(segment.departure)?.text ?? "—",
                arrival: LocalScheduleTime(segment.arrival)?.text ?? "—",
                date: formattedDay(segment.departure, input: inputDate, output: displayDate),
                seconds: seconds,
                hasTransfers: segment.has_transfers ?? false,
                transferTitle: transfers?.isEmpty == false ? transfers : nil,
                window: nil
            )
        }
        for segment in response.interval_segments ?? [] {
            try Task.checkCancellation()
            let thread = segment.thread
            let startValue = segment.interval?.begin_time ?? thread?.interval?.begin_time
            let endValue = segment.interval?.end_time ?? thread?.interval?.end_time
            let start = LocalScheduleTime(startValue)
            let end = LocalScheduleTime(endValue, allowsEndOfDay: true)
            let window = DepartureWindow(
                start: start,
                end: end,
                density: segment.interval?.density ?? thread?.interval?.density,
                coversFullDay: coversFullDay(startValue, start, endValue, end, dateFormatter: inputDate)
            )
            routes.append(makeRoute(
                thread: thread,
                departure: "—",
                arrival: "—",
                date: formattedDay(startValue, input: inputDate, output: displayDate),
                seconds: segment.duration,
                hasTransfers: segment.has_transfers ?? false,
                transferTitle: nil,
                window: window
            ))
        }
        return routes
    }

    private func coversFullDay(
        _ startValue: String?, _ start: LocalScheduleTime?,
        _ endValue: String?, _ end: LocalScheduleTime?, dateFormatter: DateFormatter
    ) -> Bool {
        guard let start, let end else { return false }
        if start.minutes == 0 && end.minutes == 1440 { return true }
        guard let startValue, let endValue,
              let firstDay = dateFormatter.date(from: String(startValue.prefix(10))),
              let lastDay = dateFormatter.date(from: String(endValue.prefix(10))) else { return false }
        let dayMinutes = Int(lastDay.timeIntervalSince(firstDay) / 60)
        return dayMinutes + end.minutes - start.minutes >= 1440
    }

    private func formattedDay(_ value: String?, input: DateFormatter, output: DateFormatter) -> String {
        guard let value, let day = input.date(from: String(value.prefix(10))) else { return "" }
        return output.string(from: day)
    }

    private static func dateFormatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = format
        return formatter
    }

    private func makeRoute(
        thread: Components.Schemas.Thread?,
        departure: String,
        arrival: String,
        date: String,
        seconds: Double?,
        hasTransfers: Bool,
        transferTitle: String?,
        window: DepartureWindow?
    ) -> TravelRoute {
        let carrier = thread?.carrier
        let minutes = max(0, seconds ?? 0) / 60
        return TravelRoute(
            departure: departure,
            arrival: arrival,
            carrier: carrier?.title ?? "Перевозчик",
            carrierContacts: carrier?.contacts,
            carrierEmail: carrier?.email,
            carrierPhone: carrier?.phone,
            carrierURL: carrier?.url,
            number: thread?.number ?? "",
            transport: thread?.transport_type ?? "Поезд",
            duration: Int(exactly: minutes.rounded(.towardZero)) ?? 0,
            date: date,
            hasTransfers: hasTransfers,
            transferTitle: transferTitle,
            departureWindow: window,
            carrierCode: carrier?.code.map(String.init),
            carrierLogoURL: TravelRoute.logoURL(from: carrier?.logo)
        )
    }
}

extension TravelFailure {
    static func from(_ error: any Error) -> Self? {
        var underlyingError = error
        for _ in 0..<4 {
            if underlyingError is CancellationError { return nil }
            if let urlError = underlyingError as? URLError {
                if urlError.code == .cancelled { return nil }
                let offlineCodes: Set<URLError.Code> = [
                    .notConnectedToInternet,
                    .networkConnectionLost,
                    .cannotConnectToHost,
                    .cannotFindHost,
                    .dnsLookupFailed,
                    .dataNotAllowed,
                    .internationalRoamingOff
                ]
                return offlineCodes.contains(urlError.code) ? .offline : .server
            }
            if let clientError = underlyingError as? ClientError {
                underlyingError = clientError.underlyingError
                continue
            }
            let wrappedError = underlyingError as NSError
            guard let error = wrappedError.userInfo[NSUnderlyingErrorKey] as? Error else { break }
            underlyingError = error
        }
        return .server
    }
}
