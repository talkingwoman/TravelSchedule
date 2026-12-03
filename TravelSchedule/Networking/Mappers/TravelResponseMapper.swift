/// Преобразует ответы API в доменные модели приложения.
actor TravelResponseMapper {
    private let cityMapper = TravelCityMapper()
    private lazy var routeMapper = TravelRouteMapper()

    /// Преобразует список населённых пунктов и станций
    /// в отсортированный список городов.
    ///
    /// - Parameter response: Ответ API со списком станций.
    /// - Returns: Список городов с доступными станциями.
    /// - Throws: CancellationError при отмене задачи.
    func cities(from response: StationsList) throws -> [TravelCity] {
        try cityMapper.cities(from: response)
    }

    /// Преобразует обычное и интервальное расписание
    /// в список маршрутов.
    func routes(from response: Routes) throws -> [TravelRoute] {
        try routeMapper.routes(from: response)
    }
}
