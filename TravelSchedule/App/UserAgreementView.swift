import Combine
import SwiftUI
import WebKit

@MainActor
final class UserAgreementViewModel: ObservableObject {
    enum State: Equatable {
        case loading
        case loaded
        case failed(TravelFailure)
    }

    @Published private(set) var state: State = .loading
    @Published private(set) var reloadID = 0

    func retry() {
        state = .loading
        reloadID += 1
    }

    func didFinish() {
        guard state == .loading else { return }
        state = .loaded
    }

    func didFail(_ failure: TravelFailure) {
        if case .failed = state { return }
        state = .failed(failure)
    }
}

struct UserAgreementView: View {
    let onFailure: (TravelFailure) -> Void
    @StateObject private var model = UserAgreementViewModel()

    var body: some View {
        VStack(spacing: 0) {
            TravelNavigationHeader(title: "Пользовательское соглашение")
            ZStack {
                AgreementWebView(reloadID: model.reloadID, onFinish: model.didFinish, onFailure: model.didFail)
                if model.state == .loading { ProgressView().controlSize(.large) }
                if case .failed = model.state {
                    Button(action: model.retry) {
                        PrimaryActionLabel(title: "Повторить")
                    }
                    .buttonStyle(.plain)
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(TravelStyle.background)
                }
            }
        }
        .onChange(of: model.state) { _, state in
            if case .failed(let failure) = state { onFailure(failure) }
        }
        .background(TravelStyle.background)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }
}

private struct AgreementWebView: UIViewRepresentable {
    let reloadID: Int
    let onFinish: () -> Void
    let onFailure: (TravelFailure) -> Void
    @Environment(\.colorScheme) private var colorScheme

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.navigationDelegate = context.coordinator
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.parent = self
        view.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light
        guard context.coordinator.reloadID != reloadID,
              let url = URL(string: "https://yandex.ru/legal/practicum_offer/") else { return }
        context.coordinator.reloadID = reloadID
        view.load(URLRequest(url: url))
    }

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.navigationDelegate = nil
        view.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var parent: AgreementWebView
        var reloadID = -1

        init(parent: AgreementWebView) { self.parent = parent }

        private func shouldAllow(_ response: URLResponse, isMainFrame: Bool) -> Bool {
            guard isMainFrame, let response = response as? HTTPURLResponse,
                  response.statusCode >= 400 else { return true }
            parent.onFailure(.server)
            return false
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
            shouldAllow(navigationResponse.response, isMainFrame: navigationResponse.isForMainFrame) ? .allow : .cancel
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.onFinish()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handle(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handle(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            parent.onFailure(.server)
        }

        private func handle(_ error: Error) {
            let error = error as NSError
            guard error.domain != NSURLErrorDomain || error.code != NSURLErrorCancelled else { return }
            let offlineCodes = [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed]
            parent.onFailure(error.domain == NSURLErrorDomain && offlineCodes.contains(error.code) ? .offline : .server)
        }
    }
}
