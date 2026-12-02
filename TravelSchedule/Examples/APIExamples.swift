#if DEBUG
import Foundation
import OpenAPIRuntime

enum APIExamples {
    static func run(client: TravelAPIClient = .shared) async {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(identifier: "Europe/Moscow")
        formatter.dateFormat = "yyyy-MM-dd"
        let date = formatter.string(from: Date())

        do {
            let response = try await client.getNearestStations(lat: 59.864177, lng: 30.319163, distance: 10)
            print("Ближайшие станции: \(response.stations?.count ?? 0)")
        } catch is CancellationError {
            return
        } catch let error as ConfigurationError {
            print("Проверьте настройки API в Secrets.xcconfig: \(errorDescription(error))")
            return
        } catch {
            print("Не удалось получить ближайшие станции: \(errorDescription(error))")
        }

        async let routes: Void = report("получить маршруты между городами") {
            let response = try await client.getSchedule(from: "c146", to: "c213", date: date, transfers: true)
            let count = (response.segments?.count ?? 0) + (response.interval_segments?.count ?? 0)
            return "Маршруты между городами: \(count)"
        }
        async let schedule: Void = inspectSchedule(client: client, date: date)
        _ = await (routes, schedule)

        async let settlement: Void = report("получить ближайший город") {
            let response = try await client.getNearestSettlement(lat: 59.864177, lng: 30.319163)
            return "Ближайший город: \(response.title ?? "не найден")"
        }
        async let carrier: Void = report("получить информацию о перевозчике") {
            let response = try await client.getCarrier(code: "112")
            return "Перевозчик: \(response.carrier?.title ?? response.carriers?.first?.title ?? "не найден")"
        }
        _ = await (settlement, carrier)

        async let stations: Void = report("получить список станций") {
            let response = try await client.getStations()
            return "Страны в списке станций: \(response.countries?.count ?? 0)"
        }
        async let copyright: Void = report("получить копирайт") {
            let response = try await client.getCopyright()
            return "Копирайт: \(response.copyright.text ?? "не указан")"
        }
        _ = await (stations, copyright)
    }

    private static func inspectSchedule(client: TravelAPIClient, date: String) async {
        let schedule: StationSchedule
        do {
            schedule = try await client.getSchedule(station: "s9600213", date: date)
            print("Рейсы на станции: \(schedule.schedule?.count ?? 0)")
        } catch is CancellationError {
            return
        } catch {
            print("Не удалось получить расписание станции: \(errorDescription(error))")
            return
        }

        guard let uid = schedule.schedule?.compactMap({ $0.thread?.uid }).first(where: { !$0.isEmpty }) else {
            print("В расписании нет рейса для проверки остановок")
            return
        }
        await report("получить остановки рейса") {
            let response = try await client.getRoute(uid: uid, date: date)
            return "Остановки рейса: \(response.stops?.count ?? 0)"
        }
    }

    private static func report(
        _ action: String,
        operation: @Sendable () async throws -> String
    ) async {
        do {
            let message = try await operation()
            if !Task.isCancelled { print(message) }
        } catch {
            if !Task.isCancelled { print("Не удалось \(action): \(errorDescription(error))") }
        }
    }

    private static func errorDescription(_ error: Error) -> String {
        if let clientError = error as? ClientError {
            return errorDescription(clientError.underlyingError)
        }

        switch error {
        case let APIError.httpStatus(code):
            return "HTTP-ошибка, код \(code)"
        case APIError.inconsistentPagination:
            return "не удалось загрузить все страницы расписания"
        case let urlError as URLError:
            return "URLError, код \(urlError.code.rawValue)"
        case is DecodingError:
            return "DecodingError: ошибка декодирования ответа"
        default:
            return String(describing: type(of: error))
        }
    }
}
#endif
