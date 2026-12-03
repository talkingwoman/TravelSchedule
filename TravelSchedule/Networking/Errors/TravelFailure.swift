import Foundation

enum TravelFailure: String, Identifiable, Sendable {
    case server
    case offline

    var id: String { rawValue }

    var title: String {
        switch self {
        case .server: NSLocalizedString("Ошибка сервера", comment: "")
        case .offline: NSLocalizedString("Нет интернета", comment: "")
        }
    }

    var imageName: String { self == .server ? "ServerError" : "NoInternet" }
}
