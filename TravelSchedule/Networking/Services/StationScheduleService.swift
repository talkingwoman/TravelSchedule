import Foundation

protocol StationScheduleServiceProtocol: Sendable {
    func getSchedule(station: String, date: String?) async throws -> StationSchedule
}

extension TravelAPIClient: StationScheduleServiceProtocol {
    func getSchedule(station: String, date: String?) async throws -> StationSchedule {
        try await request { client, apiKey in
            let response = try await client.getStationSchedule(query: .init(apikey: apiKey, station: station, date: date))
            switch response {
            case .ok(let success):
                return try success.body.json
            case .undocumented(let status, _):
                throw APIError.httpStatus(status)
            }
        }
    }
}
