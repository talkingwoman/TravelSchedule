import Combine
import Foundation

@MainActor
final class SearchViewModel: ObservableObject {
    @Published private(set) var origin: TravelPlace?
    @Published private(set) var destination: TravelPlace?
    @Published private(set) var viewedStories = Set<Int>()

    func markStoryViewed(_ id: Int) {
        viewedStories.insert(id)
    }

    func select(_ place: TravelPlace, for endpoint: Endpoint) {
        switch endpoint {
        case .origin: origin = place
        case .destination: destination = place
        }
    }

    func swapPlaces() {
        (origin, destination) = (destination, origin)
    }
}

@MainActor
final class CityPickerViewModel: ObservableObject {
    @Published var query = ""
    @Published private(set) var isLoading = false
    @Published private var cities: [TravelCity]?
    private let service: any StationsListServiceProtocol
    private let onFailure: @MainActor (TravelFailure) -> Void
    private let mapper = TravelResponseMapper()
    private var requestID: UUID?

    init(service: any StationsListServiceProtocol, onFailure: @escaping @MainActor (TravelFailure) -> Void) {
        self.service = service
        self.onFailure = onFailure
    }

    var filteredCities: [TravelCity] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let cities = cities ?? []
        return search.isEmpty ? cities : cities.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    func resetQuery() {
        query = ""
    }

    func loadCities() async {
        guard cities == nil, !Task.isCancelled else { return }
        let id = UUID()
        requestID = id
        isLoading = true
        defer {
            if requestID == id { isLoading = false }
        }
        do {
            let response = try await service.getStations()
            try Task.checkCancellation()
            guard requestID == id else { return }
            let result = try await mapper.cities(from: response)
            try Task.checkCancellation()
            guard requestID == id else { return }
            cities = result
        } catch {
            guard !Task.isCancelled, requestID == id, let failure = TravelFailure.from(error) else { return }
            onFailure(failure)
        }
    }
}

@MainActor
final class StationPickerViewModel: ObservableObject {
    @Published var query = ""
    private let city: TravelCity

    init(city: TravelCity) {
        self.city = city
    }

    var filteredStations: [TravelStation] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return search.isEmpty ? city.stations : city.stations.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    func place(for station: TravelStation) -> TravelPlace {
        TravelPlace(city: city.name, station: station.name, stationCode: station.code)
    }
}

@MainActor
final class RouteListViewModel: ObservableObject {
    @Published private(set) var isLoading = false
    @Published private(set) var filters = RouteFilters()
    @Published private var routes: [TravelRoute]?
    private let origin: TravelPlace
    private let destination: TravelPlace
    private let service: any ScheduleBetweenStationsServiceProtocol
    private let onFailure: @MainActor (TravelFailure) -> Void
    private let mapper = TravelResponseMapper()
    private var requestID: UUID?

    init(
        origin: TravelPlace,
        destination: TravelPlace,
        service: any ScheduleBetweenStationsServiceProtocol,
        onFailure: @escaping @MainActor (TravelFailure) -> Void
    ) {
        self.origin = origin
        self.destination = destination
        self.service = service
        self.onFailure = onFailure
    }

    var routeTitle: String { "\(origin.title) → \(destination.title)" }
    var hasActiveFilters: Bool { filters.isActive }
    var filteredRoutes: [TravelRoute] {
        let routes = routes ?? []
        return filters.isActive ? routes.filter(filters.includes) : routes
    }

    func apply(_ filters: RouteFilters) {
        self.filters = filters
    }

    func loadRoutes() async {
        guard routes == nil, !Task.isCancelled else { return }
        let id = UUID()
        requestID = id
        isLoading = true
        defer {
            if requestID == id { isLoading = false }
        }
        do {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = .current
            formatter.dateFormat = "yyyy-MM-dd"
            let response = try await service.getSchedule(
                from: origin.stationCode,
                to: destination.stationCode,
                date: formatter.string(from: Date()),
                transfers: true
            )
            try Task.checkCancellation()
            guard requestID == id else { return }
            let result = try await mapper.routes(from: response)
            try Task.checkCancellation()
            guard requestID == id else { return }
            routes = result
        } catch {
            guard !Task.isCancelled, requestID == id, let failure = TravelFailure.from(error) else { return }
            onFailure(failure)
        }
    }
}

@MainActor
final class TimeFilterViewModel: ObservableObject {
    @Published private(set) var filters: RouteFilters
    private let hadActiveFilters: Bool

    init(filters: RouteFilters) {
        self.filters = filters
        hadActiveFilters = filters.isActive
    }

    var canApply: Bool { filters.isActive || hadActiveFilters }

    func toggle(_ period: DeparturePeriod) {
        if filters.periods.contains(period) {
            filters.periods.remove(period)
        } else {
            filters.periods.insert(period)
        }
    }

    func selectTransfers(_ allowed: Bool) {
        filters.transfers = allowed
    }
}
