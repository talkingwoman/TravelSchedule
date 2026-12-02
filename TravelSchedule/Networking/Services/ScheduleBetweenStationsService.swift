import Foundation

protocol ScheduleBetweenStationsServiceProtocol: Sendable {
    func getSchedule(from: String, to: String, date: String?, transfers: Bool) async throws -> Routes
}

extension TravelAPIClient: ScheduleBetweenStationsServiceProtocol {
    func getSchedule(from: String, to: String, date: String?, transfers: Bool) async throws -> Routes {
        var offset = 0
        var segments: [Components.Schemas.Segment] = []
        var intervals: Routes.interval_segmentsPayload = []
        var seenSegments = Set<Components.Schemas.Segment>()
        var seenIntervals = Set<Routes.interval_segmentsPayloadPayload>()

        while true {
            let page = try await schedulePage(from: from, to: to, date: date, transfers: transfers, offset: offset)
            if let reportedOffset = page.pagination?.offset, reportedOffset != offset {
                throw APIError.inconsistentPagination
            }
            let regular = page.segments ?? []
            let interval = page.interval_segments ?? []
            let newSegments = regular.filter { seenSegments.insert($0).inserted }
            let newIntervals = interval.filter { seenIntervals.insert($0).inserted }
            if offset > 0, newSegments.isEmpty, newIntervals.isEmpty {
                throw APIError.inconsistentPagination
            }
            segments.append(contentsOf: newSegments)
            intervals.append(contentsOf: newIntervals)

            let received = regular.count + interval.count
            let step = min(received, page.pagination?.limit ?? received)
            let total = page.pagination?.total
            if let total, total > offset, step <= 0 { throw APIError.inconsistentPagination }
            guard let total, total > offset, step < total - offset else {
                var pagination = page.pagination
                if offset > 0 {
                    pagination?.offset = 0
                    pagination?.limit = segments.count + intervals.count
                }
                return Routes(pagination: pagination, segments: segments, interval_segments: intervals)
            }
            offset += step
        }
    }

    private func schedulePage(from: String, to: String, date: String?, transfers: Bool, offset: Int) async throws -> Routes {
        try await request { client, apiKey in
            let response = try await client.getScheduleBetweenStations(query: .init(
                apikey: apiKey,
                from: from,
                to: to,
                date: date,
                offset: offset,
                transfers: transfers
            ))
            switch response {
            case .ok(let success):
                return try success.body.json
            case .undocumented(let status, _):
                throw APIError.httpStatus(status)
            }
        }
    }
}
