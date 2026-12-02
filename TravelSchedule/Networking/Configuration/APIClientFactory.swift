import OpenAPIURLSession

actor TravelAPIClient {
    static let shared = TravelAPIClient()

    private typealias Connection = (client: any APIProtocol, configuration: APIConfiguration)
    private var connection: Connection?

    init() {}

    init(client: any APIProtocol, configuration: APIConfiguration) {
        connection = (client, configuration)
    }

    func request<Value: Sendable>(
        _ operation: @Sendable (any APIProtocol, String) async throws -> Value
    ) async throws -> Value {
        try Task.checkCancellation()
        let connection = try resolvedConnection()
        do {
            let result = try await operation(connection.client, connection.configuration.apiKey)
            try Task.checkCancellation()
            return result
        } catch {
            try Task.checkCancellation()
            throw error
        }
    }

    private func resolvedConnection() throws -> Connection {
        if let connection { return connection }
        let configuration = try APIConfiguration.load()
        let client = Client(serverURL: try Servers.Server1.url(), transport: URLSessionTransport())
        let result = (client: client, configuration: configuration)
        connection = result
        return result
    }
}
