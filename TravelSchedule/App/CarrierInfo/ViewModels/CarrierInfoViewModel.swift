import Combine
import Foundation

@MainActor
final class CarrierInfoViewModel: ObservableObject {
    // MARK: - Published Properties

    @Published private(set) var state: CarrierInfoState = .idle
    @Published private(set) var attempt = 0

    // MARK: - Private Properties

    private let route: TravelRoute
    private let service: any CarrierServiceProtocol
    private let onFailure: @MainActor (TravelFailure) -> Void
    private var latestRequestID: UUID?

    // MARK: - Computed Properties

    private var details: Components.Schemas.Carrier? {
        guard case .success(let carrier) = state else { return nil }
        return carrier
    }

    var name: String { nonempty(details?.title) ?? route.carrier }
    var logoName: String? { TravelRoute.logoName(for: name) ?? route.carrierLogoName }
    var logoURL: URL? { TravelRoute.logoURL(from: details?.logo) ?? route.carrierLogoURL }

    var contacts: [CarrierContact] {
        CarrierContactParser.contacts(
            email: nonempty(details?.email) ?? nonempty(route.carrierEmail),
            phone: nonempty(details?.phone) ?? nonempty(route.carrierPhone),
            website: nonempty(details?.url) ?? nonempty(route.carrierURL),
            text: additionalContacts
        )
    }

    var additionalContacts: String? {
        let text = nonempty(details?.contacts) ?? nonempty(route.carrierContacts)
        return text.map(CarrierContactParser.plainText)
    }

    // MARK: - Initialization

    init(
        route: TravelRoute,
        service: any CarrierServiceProtocol,
        onFailure: @escaping @MainActor (TravelFailure) -> Void
    ) {
        self.route = route
        self.service = service
        self.onFailure = onFailure
    }

    // MARK: - Public Methods

    func load() async {
        guard !Task.isCancelled, let code = nonempty(route.carrierCode) else { return }
        if case .success = state { return }
        let requestID = UUID()
        latestRequestID = requestID
        state = .loading

        do {
            let response = try await service.getCarrier(code: code)
            try Task.checkCancellation()
            guard latestRequestID == requestID else { return }
            let carrier = response.carrier ?? response.carriers?.first { $0.code.map(String.init) == code }
            state = .success(carrier)
        } catch {
            guard latestRequestID == requestID else { return }
            guard !Task.isCancelled, let failure = TravelFailure.from(error) else {
                state = .idle
                return
            }
            state = .failure(failure)
            onFailure(failure)
        }
    }

    func retry() {
        guard case .failure = state else { return }
        state = .idle
        attempt += 1
    }

    // MARK: - Private Methods

    private func nonempty(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
}
