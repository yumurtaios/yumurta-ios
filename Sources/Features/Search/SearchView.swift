import SwiftUI

struct SearchResult: Decodable { let shops: [Shop]?; let products: [Product]? }

/// Кэш фото товаров (id -> путь), общий на сессию. Берём из /catalog, который отдаёт фото.
enum SearchPhotoCache {
    static var map: [Int: String] = [:]
    static var loaded = false
}

struct SearchView: View {
    @State private var q = ""
    @State private var shops: [Shop] = []
    @State private var products: [Product] = []
    @State private var loading = false
    @State private var photos: [Int: String] = SearchPhotoCache.map
    @State private var recent: [RecentProduct] = RecentStore.load()
    @State private var history: [String] = SearchHistoryStore.load()
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            List {
                if q.trimmingCharacters(in: .whitespaces).count < 2 && !history.isEmpty {
                    Section("Недавние запросы") {
                        ForEach(history, id: \.self) { term in
                            Button { q = term } label: {
                                HStack {
                                    Image(systemName: "clock.arrow.circlepath").foregroundColor(.secondary)
                                    Text(term).foregroundColor(Brand.text)
                                    Spacer()
                                }
                            }
                        }
                        Button("Очистить историю", role: .destructive) { SearchHistoryStore.clear(); history = [] }
                            .font(.subheadline)
                    }
                }
                if q.trimmingCharacters(in: .whitespaces).count < 2 && !recent.isEmpty {
                    Section("Недавно смотрели") {
                        ForEach(recent) { r in
                            NavigationLink(value: ProductRoute(id: r.id, shopId: r.shopId, shopName: r.shopName)) {
                                HStack {
                                    RemoteImage(path: r.photo).frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 8))
                                    Text(r.name); Spacer(); Text(Money.rub(r.price)).foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
                if !shops.isEmpty {
                    Section("Заведения") {
                        ForEach(shops) { s in
                            NavigationLink(value: s) { Label(s.name ?? "—", systemImage: "storefront") }
                        }
                    }
                }
                if !products.isEmpty {
                    Section("Блюда") {
                        ForEach(products) { p in
                            NavigationLink(value: ProductRoute(id: p.id, shopId: p.shopId, shopName: nil)) {
                                HStack {
                                    RemoteImage(path: p.photo ?? photos[p.id]).frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 8))
                                    Text(p.name ?? "—"); Spacer(); Text(Money.rub(p.price)).foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
                if !loading && q.count >= 2 && shops.isEmpty && products.isEmpty {
                    Text("Ничего не найдено").foregroundColor(.secondary)
                }
            }
            .overlay { if loading { LoadingView() } }
            .navigationTitle("Поиск")
            .navigationDestination(for: Shop.self) { ShopView(shop: $0) }
            .navigationDestination(for: ProductRoute.self) { ProductView(route: $0) }
            .searchable(text: $q, prompt: "Блюда и заведения")
            .onChange(of: q) { _ in
                searchTask?.cancel()
                searchTask = Task {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    if !Task.isCancelled { await search() }
                }
            }
            .task { await loadPhotoMap() }
            .onAppear { recent = RecentStore.load(); history = SearchHistoryStore.load() }
        }
    }

    private func search() async {
        let query = q.trimmingCharacters(in: .whitespaces)
        guard query.count >= 2 else { shops = []; products = []; return }
        loading = true
        do {
            let r: SearchResult = try await API.shared.get("api/v1/search/smart", query: ["q": query])
            shops = r.shops ?? []; products = r.products ?? []
            if !shops.isEmpty || !products.isEmpty { SearchHistoryStore.add(query); history = SearchHistoryStore.load() }
            Track.search(query)
            await loadPhotoMap()                 // на случай, если ещё не загрузили
        } catch { shops = []; products = [] }
        loading = false
    }

    /// Один раз за сессию грузим фото из каталога и кэшируем.
    private func loadPhotoMap() async {
        guard !SearchPhotoCache.loaded else { photos = SearchPhotoCache.map; return }
        SearchPhotoCache.loaded = true
        var map: [Int: String] = [:]
        var q: [String: String] = [:]
        if let cid = Session.shared.cityId { q["city_id"] = String(cid) }
        var page = 1
        while page <= 30 {
            q["page"] = String(page)
            let batch: [CatalogItem] = (try? await API.shared.list("api/v1/catalog", query: q)) ?? []
            for it in batch where (it.type ?? "") != "service" {
                if let ph = it.photo, !ph.isEmpty { map[it.id] = ph }
            }
            if batch.count < 20 { break }
            page += 1
        }
        SearchPhotoCache.map = map
        photos = map
    }
}
