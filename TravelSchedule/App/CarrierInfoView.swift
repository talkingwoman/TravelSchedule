import Combine
import SwiftUI

@MainActor
final class CarrierInfoViewModel: ObservableObject {
    struct Contact: Identifiable {
        let title: String
        let value: String
        let url: URL?

        var id: String { title }

        init(_ title: String, value: String?, makeURL: (String) -> URL?) {
            self.title = title
            self.value = value ?? "Не указан"
            url = value.flatMap(makeURL)
        }
    }

    @Published private var details: Components.Schemas.Carrier?
    @Published private(set) var loadFailed = false
    @Published private(set) var attempt = 0

    private static let contactDetector = try? NSDataDetector(types:
        NSTextCheckingResult.CheckingType.phoneNumber.rawValue | NSTextCheckingResult.CheckingType.link.rawValue
    )
    private let route: TravelRoute
    private let service: any CarrierServiceProtocol
    private let onFailure: @MainActor (TravelFailure) -> Void
    private var hasLoaded = false

    init(route: TravelRoute, service: any CarrierServiceProtocol,
         onFailure: @escaping @MainActor (TravelFailure) -> Void) {
        self.route = route
        self.service = service
        self.onFailure = onFailure
    }

    var name: String { Self.nonempty(details?.title) ?? route.carrier }
    var logoName: String? { TravelRoute.logoName(for: name) ?? route.carrierLogoName }
    var logoURL: URL? { TravelRoute.logoURL(from: details?.logo) ?? route.carrierLogoURL }

    var contacts: [Contact] {
        var email = Self.nonempty(details?.email) ?? Self.nonempty(route.carrierEmail)
        var phone = Self.nonempty(details?.phone) ?? Self.nonempty(route.carrierPhone)
        if email == nil || phone == nil, let text = additionalContacts, let detector = Self.contactDetector {
            for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                if email == nil, let url = match.url, url.scheme == "mailto",
                   let address = URLComponents(url: url, resolvingAgainstBaseURL: false)?.path,
                   CarrierLink.email(address) != nil {
                    email = address
                }
                if phone == nil, match.resultType == .phoneNumber, let range = Range(match.range, in: text) {
                    let number = String(text[range])
                    if (10...15).contains(number.filter(\.isNumber).count), CarrierLink.phone(number) != nil {
                        phone = number
                    }
                }
                if email != nil, phone != nil { break }
            }
        }
        var contacts = [
            Contact("E-mail", value: email, makeURL: CarrierLink.email),
            Contact("Телефон", value: phone, makeURL: CarrierLink.phone)
        ]
        if let website = Self.nonempty(details?.url) ?? Self.nonempty(route.carrierURL) {
            contacts.append(Contact("Сайт", value: website, makeURL: CarrierLink.website))
        }
        return contacts
    }

    var additionalContacts: String? {
        let text = Self.nonempty(details?.contacts) ?? Self.nonempty(route.carrierContacts)
        return text.map(Self.plainContacts)
    }

    func load() async {
        guard !hasLoaded, !Task.isCancelled, let code = route.carrierCode else { return }
        loadFailed = false
        do {
            let response = try await service.getCarrier(code: code)
            try Task.checkCancellation()
            details = response.carrier ?? response.carriers?.first { $0.code.map(String.init) == code }
            hasLoaded = true
        } catch {
            guard !Task.isCancelled, let failure = TravelFailure.from(error) else { return }
            loadFailed = true
            onFailure(failure)
        }
    }

    func retry() {
        loadFailed = false
        attempt += 1
    }

    private static func plainContacts(_ value: String) -> String {
        value
            .replacingOccurrences(of: "(?i)<br\\s*/?>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    }

    private static func nonempty(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
}

struct CarrierInfoView: View {
    @StateObject private var model: CarrierInfoViewModel

    init(route: TravelRoute, service: any CarrierServiceProtocol = TravelAPIClient.shared,
         onFailure: @escaping @MainActor (TravelFailure) -> Void) {
        _model = StateObject(wrappedValue: CarrierInfoViewModel(route: route, service: service, onFailure: onFailure))
    }

    var body: some View {
        VStack(spacing: 0) {
            TravelNavigationHeader(title: "Информация о перевозчике")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Group {
                        if let url = model.logoURL {
                            AsyncImage(url: url) { phase in
                                if let image = phase.image {
                                    image.resizable().scaledToFit()
                                } else {
                                    fallbackLogo
                                }
                            }
                        } else {
                            fallbackLogo
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity)
                    .frame(height: 104)
                    .background(.white, in: RoundedRectangle(cornerRadius: 24))
                    .accessibilityHidden(true)

                    Text(model.name)
                        .font(.system(size: 24, weight: .bold))
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(model.contacts) { contact in
                            contactRow(contact)
                        }
                        if let contacts = model.additionalContacts {
                            Text(contacts).font(.system(size: 17))
                        }
                    }
                    if model.loadFailed {
                        Button(action: model.retry) {
                            PrimaryActionLabel(title: "Повторить")
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
        .background(TravelStyle.background)
        .task(id: model.attempt) { await model.load() }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }

    @ViewBuilder
    private var fallbackLogo: some View {
        if let name = model.logoName {
            Image(name).resizable().scaledToFit()
        } else {
            Image(systemName: "tram.fill")
                .resizable().scaledToFit()
                .foregroundStyle(TravelStyle.blue)
        }
    }

    private func contactRow(_ contact: CarrierInfoViewModel.Contact) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(contact.title).font(.system(size: 17))
            if let url = contact.url {
                Link(contact.value, destination: url)
                    .font(.system(size: 12))
                    .foregroundStyle(TravelStyle.blue)
            } else {
                Text(contact.value)
                    .font(.system(size: 12))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
    }
}

enum CarrierLink {
    static func website(_ value: String) -> URL? {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        let address = value.contains(":") ? value : "https://" + value
        guard let url = URL(string: address),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, host.contains("."),
              url.user == nil, url.password == nil else { return nil }
        return url
    }

    static func email(_ value: String) -> URL? {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."),
              value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = value
        return components.url
    }

    static func phone(_ value: String) -> URL? {
        let allowed = CharacterSet(charactersIn: "+0123456789 ()-.")
        guard value.rangeOfCharacter(from: allowed.inverted) == nil else { return nil }
        let number = value.filter { "+0123456789".contains($0) }
        guard number.contains(where: { $0.isNumber }),
              !number.dropFirst().contains("+") else { return nil }
        return URL(string: "tel:" + number)
    }
}
