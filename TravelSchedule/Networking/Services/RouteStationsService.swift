import Foundation

protocol RouteStationsServiceProtocol: Sendable {
    func getRoute(uid: String, date: String?) async throws -> RouteStations
}

extension TravelAPIClient: RouteStationsServiceProtocol {
    func getRoute(uid: String, date: String?) async throws -> RouteStations {
        try await request { client, apiKey in
            let response = try await client.getRouteStations(query: .init(apikey: apiKey, uid: uid, date: date))
            switch response {
            case .ok(let success):
                return try success.body.json
            case .undocumented(let status, _):
                throw APIError.httpStatus(status)
            }
        }
    }
}
