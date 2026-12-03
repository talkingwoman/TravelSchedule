import Foundation

struct TravelCityMapper {
    func cities(from response: StationsList) throws -> [TravelCity] {
        let regions = (response.countries ?? []).lazy.flatMap { $0.regions ?? [] }
        let settlements = regions.flatMap { $0.settlements ?? [] }
        let cities = try settlements.compactMap(makeCity)
        try Task.checkCancellation()
        return cities.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func makeCity(from settlement: Components.Schemas.Settlement) throws -> TravelCity? {
        try Task.checkCancellation()
        guard let name = settlement.title, let code = settlement.codes?.yandex_code else { return nil }
        let stations = try (settlement.stations ?? []).compactMap(makeStation)
        guard !stations.isEmpty else { return nil }
        let sortedStations = stations.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return TravelCity(name: name, code: code, stations: sortedStations)
    }

    private func makeStation(from station: Components.Schemas.Station) throws -> TravelStation? {
        try Task.checkCancellation()
        guard let name = station.title, let code = station.codes?.yandex_code ?? station.code else { return nil }
        return TravelStation(name: name, code: code)
    }
}
