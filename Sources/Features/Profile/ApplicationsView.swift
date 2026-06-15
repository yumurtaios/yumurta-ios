import SwiftUI

struct ApplicationsView: View {
    @State private var items: [Application] = []
    @State private var loading = true
    var body: some View {
        Group {
            if loading { LoadingView() }
            else if items.isEmpty { EmptyBox(icon: "📨", title: "Откликов нет") }
            else {
                List(items) { a in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text(a.title ?? "Отклик").bold(); Spacer(); StatusBadge(status: a.status) }
                        if let s = a.shop { Text(s).font(.subheadline).foregroundColor(.secondary) }
                        Text(DateFmt.short(a.createdAt)).font(.caption).foregroundColor(.secondary)
                    }.padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Мои отклики").navigationBarTitleDisplayMode(.inline)
        .task { do { items = try await API.shared.list("api/v1/profile/applications") } catch {}; loading = false }
    }
}
