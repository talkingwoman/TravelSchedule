import Foundation

struct TravelRouteMapper {
    private enum Constants {
        static let minutesPerDay = 1_440
        static let secondsPerMinute = 60.0
        static let transferSeparator = ", "
        static let unavailableValue = NSLocalizedString("—", comment: "")
        static let defaultCarrierName = NSLocalizedString("Перевозчик", comment: "")
        static let defaultTransport = NSLocalizedString("Поезд", comment: "")
    }

    private struct RouteMappingData {
        let thread: Components.Schemas.Thread?
        let departure: String
        let arrival: String
        let date: String
        let seconds: Double?
        let hasTransfers: Bool
        let transferTitle: String?
        let window: DepartureWindow?
    }

    private let dateFormatter = TravelDateFormatter()

    func routes(from response: Routes) throws -> [TravelRoute] {
        let scheduledRoutes = try mapScheduledRoutes(from: response)
        let intervalRoutes = try mapIntervalRoutes(from: response)
        try Task.checkCancellation()
        return scheduledRoutes + intervalRoutes
    }

    private func mapScheduledRoutes(from response: Routes) throws -> [TravelRoute] {
        try (response.segments ?? []).map { segment in
            try Task.checkCancellation()
            let transfers = segment.transfers?.compactMap(\.title).joined(separator: Constants.transferSeparator)
            let data = RouteMappingData(
                thread: segment.thread ?? segment.details?.lazy.compactMap(\.thread).first,
                departure: LocalScheduleTime(segment.departure)?.text ?? Constants.unavailableValue,
                arrival: LocalScheduleTime(segment.arrival)?.text ?? Constants.unavailableValue,
                date: dateFormatter.formattedDay(segment.departure),
                seconds: segment.duration ?? segment.details?.reduce(0) { $0 + ($1.duration ?? 0) },
                hasTransfers: segment.has_transfers ?? false,
                transferTitle: transfers?.isEmpty == false ? transfers : nil,
                window: nil
            )
            return makeRoute(from: data)
        }
    }

    private func mapIntervalRoutes(from response: Routes) throws -> [TravelRoute] {
        try (response.interval_segments ?? []).map { segment in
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
                coversFullDay: coversFullDay(from: start, on: startValue, to: end, on: endValue)
            )
            let data = RouteMappingData(
                thread: thread,
                departure: Constants.unavailableValue,
                arrival: Constants.unavailableValue,
                date: dateFormatter.formattedDay(startValue),
                seconds: segment.duration,
                hasTransfers: segment.has_transfers ?? false,
                transferTitle: nil,
                window: window
            )
            return makeRoute(from: data)
        }
    }

    private func coversFullDay(
        from start: LocalScheduleTime?, on startValue: String?,
        to end: LocalScheduleTime?, on endValue: String?
    ) -> Bool {
        guard let start, let end else { return false }
        if start.minutes == 0 && end.minutes == Constants.minutesPerDay { return true }
        guard let firstDay = dateFormatter.day(from: startValue),
              let lastDay = dateFormatter.day(from: endValue) else { return false }
        let dayMinutes = Int(lastDay.timeIntervalSince(firstDay) / Constants.secondsPerMinute)
        return dayMinutes + end.minutes - start.minutes >= Constants.minutesPerDay
    }

    private func makeRoute(from data: RouteMappingData) -> TravelRoute {
        let carrier = data.thread?.carrier
        let minutes = max(0, data.seconds ?? 0) / Constants.secondsPerMinute
        return TravelRoute(
            departure: data.departure,
            arrival: data.arrival,
            carrier: carrier?.title ?? Constants.defaultCarrierName,
            carrierContacts: carrier?.contacts,
            carrierEmail: carrier?.email,
            carrierPhone: carrier?.phone,
            carrierURL: carrier?.url,
            number: data.thread?.number ?? "",
            transport: data.thread?.transport_type ?? Constants.defaultTransport,
            duration: Int(exactly: minutes.rounded(.towardZero)) ?? 0,
            date: data.date,
            hasTransfers: data.hasTransfers,
            transferTitle: data.transferTitle,
            departureWindow: data.window,
            carrierCode: carrier?.code.map(String.init),
            carrierLogoURL: TravelRoute.logoURL(from: carrier?.logo)
        )
    }
}
