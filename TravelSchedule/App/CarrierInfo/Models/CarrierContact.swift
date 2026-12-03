import Foundation

struct CarrierContact: Identifiable {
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
