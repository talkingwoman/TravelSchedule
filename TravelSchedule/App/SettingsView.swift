import Combine
import SwiftUI

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var isDarkTheme: Bool {
        didSet { defaults.set(isDarkTheme, forKey: Self.themeKey) }
    }
    let version: String

    private static let themeKey = "isDarkTheme"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isDarkTheme = defaults.bool(forKey: Self.themeKey)
        version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsViewModel
    let onFailure: (TravelFailure) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Toggle("Темная тема", isOn: $model.isDarkTheme)
                .tint(TravelStyle.blue)
                .frame(minHeight: 60)
            NavigationLink {
                UserAgreementView(onFailure: onFailure)
            } label: {
                HStack {
                    Text("Пользовательское соглашение")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 20, weight: .medium))
                }
                .frame(minHeight: 60)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer()
            VStack(spacing: 16) {
                Text("Приложение использует API «Яндекс.Расписания»")
                Text("Версия \(model.version) (beta)")
            }
            .font(.system(size: 12))
            .multilineTextAlignment(.center)
            .padding(.bottom, 24)
        }
        .font(.system(size: 17))
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .background(TravelStyle.background)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }
}
