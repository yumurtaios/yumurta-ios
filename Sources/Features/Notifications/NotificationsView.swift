import SwiftUI

struct NotificationsView: View {
    @State private var items: [AppNotification] = []
    @State private var loading = true
    var body: some View {
        Group {
            if loading { ListRowsSkeleton() }
            else if items.isEmpty { EmptyBox(icon: "🔔", title: "Уведомлений нет") }
            else {
                List(items) { n in
                    HStack(alignment: .top, spacing: 10) {
                        Circle().fill(n.read ? Color.clear : Brand.accent).frame(width: 8, height: 8).padding(.top, 6)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(n.title ?? "—").font(.subheadline).bold()
                            if let b = n.body { Text(b).font(.footnote).foregroundColor(.secondary) }
                            Text(DateFmt.short(n.createdAt)).font(.caption2).foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Уведомления").navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }
    private func load() async {
        do {
            items = try await API.shared.list("api/v1/notifications")
            let unread = items.filter { !$0.read }.map { $0.id }
            if !unread.isEmpty { try? await API.shared.postVoid("api/v1/notifications/read", body: NotifReadBody(ids: unread)) }
        } catch {}
        loading = false
    }
}
