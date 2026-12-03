import SwiftUI

struct CarrierContactRowView: View {
    let contact: CarrierContact

    var body: some View {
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
