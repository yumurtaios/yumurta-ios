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
    @State private var priceMin = ""
    @State private var priceMax = ""
    @State private var ratingMin: Double? = nil
    @State private var sortMode: String? = nil

    // Фильтры применяет СЕРВЕР (Фаза 1.4): /search/smart?price_min&price_max&rating&sort —
    // фильтрация ДО LIMIT (честная выдача, а не пост-фильтр по первым 20 результатам).
    private var filteredProducts: [Product] { products }
    private var filteredShops: [Shop] { shops }
    @ViewBuilder private func filterChip(_ title: String, _ on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(title).font(.caption)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(on ? Brand.accent : Brand.card)
                .foregroundColor(on ? .white : Brand.text)
                .clipShape(Capsule())
        }.buttonStyle(.plain)
    }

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
                if !shops.isEmpty || !products.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            HStack {
                                TextField("Цена от", text: $priceMin).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                                    .onChange(of: priceMin) { _ in requery() }
                                TextField("до", text: $priceMax).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                                    .onChange(of: priceMax) { _ in requery() }
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    filterChip("4★+", ratingMin == 4) { ratingMin = ratingMin == 4 ? nil : 4; requery() }
                                    filterChip("4.5★+", ratingMin == 4.5) { ratingMin = ratingMin == 4.5 ? nil : 4.5; requery() }
                                    filterChip("Дешевле", sortMode == "price_asc") { sortMode = sortMode == "price_asc" ? nil : "price_asc"; requery() }
                                    filterChip("Дороже", sortMode == "price_desc") { sortMode = sortMode == "price_desc" ? nil : "price_desc"; requery() }
                                }
                            }
                        }
                    }
                }
                if !filteredShops.isEmpty {
                    Section("Заведения") {
                        ForEach(filteredShops) { s in
                            NavigationLink(value: s) { Label(s.name ?? "—", systemImage: "storefront") }
                        }
                    }
                }
                if !filteredProducts.isEmpty {
                    Section("Блюда") {
                        ForEach(filteredProducts) { p in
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
                } else if !loading && (!shops.isEmpty || !products.isEmpty) && filteredShops.isEmpty && filteredProducts.isEmpty {
                    Text("По фильтрам ничего не найдено").foregroundColor(.secondary)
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

    /// Перезапрос при смене фильтра (с тем же дебаунсом, без записи в историю).
    private func requery() {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if !Task.isCancelled { await search(recordHistory: false) }
        }
    }

    private func search(recordHistory: Bool = true) async {
        let query = q.trimmingCharacters(in: .whitespaces)
        guard query.count >= 2 else { shops = []; products = []; return }
        loading = true
        do {
            // Аддитивные серверные фильтры (Фаза 1.4): сервер фильтрует до LIMIT.
            var params: [String: String] = ["q": query]
            if !priceMin.isEmpty { params["price_min"] = priceMin }
            if !priceMax.isEmpty { params["price_max"] = priceMax }
            if let rm = ratingMin { params["rating"] = String(rm) }
            if let sm = sortMode { params["sort"] = sm }
            let r: SearchResult = try await API.shared.get("api/v1/search/smart", query: params)
            shops = r.shops ?? []; products = r.products ?? []
            if recordHistory && (!shops.isEmpty || !products.isEmpty) { SearchHistoryStore.add(query); history = SearchHistoryStore.load() }
            if recordHistory { Track.search(query) }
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
