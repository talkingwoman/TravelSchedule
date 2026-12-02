import Foundation

protocol StationsListServiceProtocol: Sendable {
    func getStations() async throws -> StationsList
}

extension TravelAPIClient: StationsListServiceProtocol {
    private static let maximumStationsResponseBytes = 50 * 1024 * 1024

    func getStations() async throws -> StationsList {
        try await request { client, apiKey in
            let response = try await client.getAllStations(query: .init(apikey: apiKey))
            switch response {
            case .ok(let success):
                let data = try await Data(collecting: success.body.html, upTo: Self.maximumStationsResponseBytes)
                try Task.checkCancellation()
                return try JSONDecoder().decode(StationsList.self, from: data)
            case .undocumented(let status, _):
                throw APIError.httpStatus(status)
            }
        }
    }
}
