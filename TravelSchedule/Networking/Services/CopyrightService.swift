import Foundation

protocol CopyrightServiceProtocol: Sendable {
    func getCopyright() async throws -> Copyright
}

extension TravelAPIClient: CopyrightServiceProtocol {
    func getCopyright() async throws -> Copyright {
        try await request { client, apiKey in
            let response = try await client.getCopyright(query: .init(apikey: apiKey))
            switch response {
            case .ok(let success):
                return try success.body.json
            case .undocumented(let status, _):
                throw APIError.httpStatus(status)
            }
        }
    }
}
