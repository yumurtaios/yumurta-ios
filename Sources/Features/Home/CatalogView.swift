import SwiftUI

/// Общий каталог: все товары и услуги города. GET /api/v1/catalog
struct CatalogView: View {
    @State private var items: [CatalogItem] = []
    @State private var loading = true
    @State private var filter = 0   // 0 — все, 1 — товары, 2 — услуги

    private var shown: [CatalogItem] {
        switch filter {
        case 1: return items.filter { $0.type == "product" }
        case 2: return items.filter { $0.type == "service" }
        default: return items
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $filter) {
                Text("Все").tag(0)
                Text("Товары").tag(1)
                Text("Услуги").tag(2)
            }.pickerStyle(.segmented).padding()
            Group {
                if loading { LoadingView() }
                else if shown.isEmpty { EmptyBox(icon: "🛍", title: "Пока пусто") }
                else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(shown, id: \.uid) { it in row(it) }
                        }.padding()
                    }
                }
            }
        }
        .background(Brand.bg.ignoresSafeArea())
        .navigationTitle("Каталог").navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func row(_ it: CatalogItem) -> some View {
        if it.type == "service" {
            NavigationLink { ShopView(shop: catalogShop(it)) } label: { card(it, service: true) }.buttonStyle(.plain)
        } else {
            NavigationLink { ProductView(route: ProductRoute(id: it.id, shopId: nil, shopName: it.shopName)) } label: { card(it, service: false) }.buttonStyle(.plain)
        }
    }

    private func card(_ it: CatalogItem, service: Bool) -> some View {
        HStack(spacing: 12) {
            RemoteImage(path: it.photo).frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text(it.name ?? "—").font(.subheadline).bold().foregroundColor(Brand.text).lineLimit(2)
                HStack(spacing: 6) {
                    if service {
                        Text("Услуга").font(.caption2).bold().foregroundColor(Brand.accent)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Brand.accent.opacity(0.15)).clipShape(Capsule())
                    }
                    Text(it.shopName ?? "").font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Text(Money.rub(it.price)).bold().foregroundColor(Brand.text)
        }
        .padding(12).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func catalogShop(_ it: CatalogItem) -> Shop {
        Shop(id: 0, slug: it.shopSlug, name: it.shopName, logo: nil, cover: nil, banner: nil,
             rating: nil, category: nil, deliveryTime: nil, isOpen: nil, shopMode: nil, address: nil)
    }

    private func load() async {
        loading = true
        var all: [CatalogItem] = []
        var q: [String: String] = [:]
        if let cid = Session.shared.cityId { q["city_id"] = String(cid) }
        var page = 1
        while page <= 30 {                         // предохранитель от бесконечного цикла
            q["page"] = String(page)
            let batch: [CatalogItem] = (try? await API.shared.list("api/v1/catalog", query: q)) ?? []
            all += batch
            if batch.count < 20 { break }          // последняя страница
            page += 1
        }
        items = all
        loading = false
    }
}
