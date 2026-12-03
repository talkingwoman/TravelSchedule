import SwiftUI

struct CarrierInfoView: View {
    // MARK: - Private Properties

    @StateObject private var viewModel: CarrierInfoViewModel

    // MARK: - Initialization

    init(
        route: TravelRoute,
        service: any CarrierServiceProtocol = TravelAPIClient.shared,
        onFailure: @escaping @MainActor (TravelFailure) -> Void
    ) {
        _viewModel = StateObject(wrappedValue: CarrierInfoViewModel(route: route, service: service, onFailure: onFailure))
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            TravelNavigationHeader(title: "Информация о перевозчике")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    carrierLogoView
                    carrierNameView
                    contactsView
                    retryButton
                }
                .padding(16)
            }
        }
        .background(TravelStyle.background)
        .task(id: viewModel.attempt) { await viewModel.load() }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: - Private Views

    private var carrierLogoView: some View {
        Group {
            if let url = viewModel.logoURL {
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
    }

    @ViewBuilder
    private var fallbackLogo: some View {
        if let name = viewModel.logoName {
            Image(name).resizable().scaledToFit()
        } else {
            Image(systemName: "tram.fill")
                .resizable().scaledToFit()
                .foregroundStyle(TravelStyle.blue)
        }
    }

    private var carrierNameView: some View {
        Text(viewModel.name)
            .font(.system(size: 24, weight: .bold))
    }

    private var contactsView: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(viewModel.contacts) { contact in
                CarrierContactRowView(contact: contact)
            }
            if let contacts = viewModel.additionalContacts {
                Text(contacts).font(.system(size: 17))
            }
        }
    }

    @ViewBuilder
    private var retryButton: some View {
        if case .failure = viewModel.state {
            Button(action: viewModel.retry) {
                PrimaryActionLabel(title: "Повторить")
            }
            .buttonStyle(.plain)
        }
    }
}
