import Foundation

protocol CarrierServiceProtocol: Sendable {
    func getCarrier(code: String) async throws -> CarrierInfo
}

extension TravelAPIClient: CarrierServiceProtocol {
    func getCarrier(code: String) async throws -> CarrierInfo {
        try await request { client, apiKey in
            let response = try await client.getCarrierInfo(query: .init(apikey: apiKey, code: code))
            switch response {
            case .ok(let success):
                return try success.body.json
            case .undocumented(let status, _):
                throw APIError.httpStatus(status)
            }
        }
    }
}
