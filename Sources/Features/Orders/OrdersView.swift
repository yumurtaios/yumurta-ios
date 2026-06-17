import SwiftUI

struct OrdersView: View {
    @EnvironmentObject var session: Session
    @State private var orders: [Order] = []
    @State private var loading = false
    @State private var showAuth = false

    var body: some View {
        NavigationStack {
            Group {
                if !session.isLoggedIn {
                    VStack(spacing: 16) {
                        Text("🔐").font(.system(size: 48))
                        Text("Войдите в аккаунт").font(.headline)
                        Text("Чтобы видеть свои заказы").font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
                        Button("Войти") { showAuth = true }.buttonStyle(.borderedProminent).tint(Brand.accent)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity).padding()
                } else if loading && orders.isEmpty { LoadingView() }
                else if orders.isEmpty { EmptyBox(icon: "🧾", title: "Заказов пока нет") }
                else {
                    List(orders) { o in
                        NavigationLink(value: o.id) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("№ \(o.dailyNumber ?? o.id)").bold()
                                    Spacer(); StatusBadge(status: o.status)
                                }
                                if let n = o.shopName { Text(n).font(.subheadline).foregroundColor(.secondary) }
                                HStack {
                                    Text(DateFmt.short(o.createdAt)).font(.caption).foregroundColor(.secondary)
                                    Spacer(); Text(Money.rub(o.total)).bold()
                                }
                            }.padding(.vertical, 4)
                        }
                    }
                    .refreshable { await load() }
                }
            }
            .navigationTitle("Заказы")
            .navigationDestination(for: Int.self) { OrderDetailView(orderId: $0) }
            .sheet(isPresented: $showAuth) { AuthView() }
            .task { if session.isLoggedIn { await load() } }
            .onChange(of: session.isLoggedIn) { logged in if logged { Task { await load() } } }
        }
    }
    private func load() async {
        loading = true
        do { orders = try await API.shared.list("api/v1/orders") } catch {}
        loading = false
    }
}
