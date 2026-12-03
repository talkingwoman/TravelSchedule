import Foundation
import OpenAPIRuntime

extension TravelFailure {
    private enum Constants {
        static let maximumErrorDepth = 4
        static let offlineCodes: Set<URLError.Code> = [
            .notConnectedToInternet,
            .networkConnectionLost,
            .cannotConnectToHost,
            .cannotFindHost,
            .dnsLookupFailed,
            .dataNotAllowed,
            .internationalRoamingOff
        ]
    }

    static func from(_ error: any Error) -> Self? {
        var underlyingError = error
        for _ in 0..<Constants.maximumErrorDepth {
            if underlyingError is CancellationError { return nil }
            if let urlError = underlyingError as? URLError {
                if urlError.code == .cancelled { return nil }
                return Constants.offlineCodes.contains(urlError.code) ? .offline : .server
            }
            if let clientError = underlyingError as? ClientError {
                underlyingError = clientError.underlyingError
                continue
            }
            let wrappedError = underlyingError as NSError
            guard let error = wrappedError.userInfo[NSUnderlyingErrorKey] as? Error else { break }
            underlyingError = error
        }
        return .server
    }
}
