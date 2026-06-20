import SwiftUI

/// Общий каталог города: товары и услуги плиткой 2-в-ряд с фильтром по категориям.
struct CatalogView: View {
    @State private var items: [CatalogItem] = []
    @State private var loading = true
    @State private var selectedCat: String? = nil   // nil = «Все»

    private let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    private var categories: [String] {
        var seen: [String] = []
        for it in items {
            if let c = it.category, !c.isEmpty, !seen.contains(c) { seen.append(c) }
        }
        return seen
    }
    private var shown: [CatalogItem] {
        guard let c = selectedCat else { return items }
        return items.filter { $0.category == c }
    }

    var body: some View {
        VStack(spacing: 0) {
            if !categories.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("Все", active: selectedCat == nil) { selectedCat = nil }
                        ForEach(categories, id: \.self) { c in
                            chip(c, active: selectedCat == c) { selectedCat = c }
                        }
                    }.padding(.horizontal).padding(.vertical, 8)
                }
            }
            Group {
                if loading { ProductGridSkeleton() }
                else if shown.isEmpty { EmptyBox(icon: "🛍", title: "Пока пусто") }
                else {
                    ScrollView {
                        LazyVGrid(columns: cols, spacing: 12) {
                            ForEach(shown, id: \.uid) { it in tile(it) }
                        }.padding()
                    }
                }
            }
        }
        .background(Brand.bg.ignoresSafeArea())
        .navigationTitle("Каталог").navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func chip(_ title: String, active: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(title).font(.subheadline).bold()
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(active ? Brand.accent : Brand.card)
                .foregroundColor(active ? .white : Brand.text)
                .clipShape(Capsule())
        }
    }

    @ViewBuilder private func tile(_ it: CatalogItem) -> some View {
        if it.type == "service" {
            NavigationLink { ShopView(shop: catalogShop(it)) } label: { tileBody(it, service: true) }.buttonStyle(.plain)
        } else {
            NavigationLink { ProductView(route: ProductRoute(id: it.id, shopId: nil, shopName: it.shopName)) } label: { tileBody(it, service: false) }.buttonStyle(.plain)
        }
    }

    private func tileBody(_ it: CatalogItem, service: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                RemoteImage(path: it.photo).frame(height: 150).frame(maxWidth: .infinity).clipped()
                if service {
                    Text("Услуга").font(.caption2).bold().foregroundColor(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Brand.accent).clipShape(Capsule()).padding(8)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(it.name ?? "—").font(.subheadline).bold().foregroundColor(Brand.text)
                    .lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                Text(Money.rub(it.price)).font(.subheadline).bold().foregroundColor(Brand.accent)
            }.padding(10)
        }
        .background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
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
        while page <= 30 {
            q["page"] = String(page)
            let batch: [CatalogItem] = (try? await API.shared.list("api/v1/catalog", query: q)) ?? []
            all += batch
            if batch.count < 20 { break }
            page += 1
        }
        items = all
        loading = false
    }
}
