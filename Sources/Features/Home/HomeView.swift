import SwiftUI

private enum HomeRoute {
    case shop(Shop)
    case product(ProductRoute)
}

struct HomeView: View {
    @EnvironmentObject var session: Session
    @State private var cities: [City] = []
    @State private var banners: [Banner] = []
    @State private var shops: [Shop] = []
    @State private var loading = true
    @State private var error: String?
    @State private var showCityPicker = false
    @State private var citySearch = ""
    @State private var route: HomeRoute?
    @State private var typeFilter = "all"
    @State private var popular: [CatalogItem] = []
    @State private var forYou: [CatalogItem] = []   // «Для вас» — личные рекомендации (Фаза 1.5)
    @State private var sortBy = "default"
    @State private var openOnly = false
    @State private var recentOrders: [Order] = []
    @State private var showStories = false
    @State private var storyIndex = 0
    // Орг-типы: сетка категорий для «Магазины»/«Услуги».
    @State private var cats: [OrgCategory] = []
    @State private var selectedCat: Int? = nil
    @State private var selectedCatName: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Фиксированная полоса фильтра НАД списком — отдельная зона нажатия,
                // не пересекается с карточками заведений.
                filterBar
                if !loading && error == nil && !shops.isEmpty { sortFilterBar }
                Group {
                    if loading { ShopListSkeleton() }
                    else if let e = error { ErrorBox(message: e) { Task { await load() } } }
                    else {
                        ScrollView {
                            if !recentOrders.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Заказать снова").font(.headline).padding(.horizontal)
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(recentOrders) { o in
                                                Button {
                                                    Task { if await Reorder.perform(orderId: o.id) { DeepLinkRouter.shared.requestedTab = 2 } }
                                                } label: {
                                                    HStack(spacing: 10) {
                                                        RemoteImage(path: o.shopLogo).frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 10))
                                                        VStack(alignment: .leading, spacing: 2) {
                                                            Text(o.shopName ?? "Заказ").font(.subheadline).bold().foregroundColor(Brand.text).lineLimit(1)
                                                            Label("Повторить", systemImage: "arrow.clockwise").font(.caption).foregroundColor(Brand.accent)
                                                        }
                                                    }
                                                    .padding(10).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
                                                }.buttonStyle(.plain)
                                            }
                                        }.padding(.horizontal)
                                    }
                                }.padding(.top, 8)
                            }
                            // «Для вас» — личные рекомендации по истории заказов (Фаза 1.5, только авторизованным).
                            if !forYou.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Для вас").font(.headline).padding(.horizontal)
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(forYou, id: \.uid) { it in
                                                Button { route = .product(ProductRoute(id: it.id, shopId: nil, shopName: it.shopName)) } label: {
                                                    VStack(alignment: .leading, spacing: 4) {
                                                        RemoteImage(path: it.photo).frame(width: 140, height: 110).clipped().clipShape(RoundedRectangle(cornerRadius: 12))
                                                        Text(it.name ?? "—").font(.caption).foregroundColor(Brand.text).lineLimit(2).frame(width: 140, alignment: .leading)
                                                        Text(Money.rub(it.price)).font(.caption).bold().foregroundColor(Brand.accent)
                                                    }.frame(width: 140)
                                                }.buttonStyle(.plain)
                                            }
                                        }.padding(.horizontal)
                                    }
                                }.padding(.top, 8)
                            }
                            if !popular.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Популярное в городе").font(.headline).padding(.horizontal)
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(popular, id: \.uid) { it in
                                                Button { route = .product(ProductRoute(id: it.id, shopId: nil, shopName: it.shopName)) } label: {
                                                    VStack(alignment: .leading, spacing: 4) {
                                                        RemoteImage(path: it.photo).frame(width: 140, height: 110).clipped().clipShape(RoundedRectangle(cornerRadius: 12))
                                                        Text(it.name ?? "—").font(.caption).foregroundColor(Brand.text).lineLimit(2).frame(width: 140, alignment: .leading)
                                                        Text(Money.rub(it.price)).font(.caption).bold().foregroundColor(Brand.accent)
                                                    }.frame(width: 140)
                                                }.buttonStyle(.plain)
                                            }
                                        }.padding(.horizontal)
                                    }
                                }.padding(.top, 8)
                            }
                            if !banners.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 14) {
                                        ForEach(Array(banners.enumerated()), id: \.element.id) { i, b in
                                            Button { storyIndex = i; showStories = true } label: {
                                                VStack(spacing: 6) {
                                                    RemoteImage(path: b.image)
                                                        .frame(width: 64, height: 64).clipShape(Circle())
                                                        .overlay(Circle().stroke(LinearGradient(colors: [Brand.accent, .orange], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2.5))
                                                    if let t = b.title { Text(t).font(.caption2).foregroundColor(Brand.text).lineLimit(1).frame(width: 68) }
                                                }
                                            }.buttonStyle(.plain)
                                        }
                                    }.padding(.horizontal)
                                }.padding(.top, 8)
                                .fullScreenCover(isPresented: $showStories) {
                                    StoriesView(stories: banners, index: storyIndex)
                                }
                            }
                            if showGrid {
                                categoryGrid
                            } else {
                                if let name = selectedCatName {
                                    Button { backToCats() } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "chevron.left").font(.caption).bold()
                                            Text(name).font(.subheadline).bold()
                                        }.foregroundColor(Brand.accent)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal).padding(.top, 8)
                                }
                                LazyVStack(spacing: 14) {
                                    ForEach(displayedShops) { shop in
                                        Button { route = .shop(shop) } label: { ShopCard(shop: shop) }
                                            .buttonStyle(.plain)
                                    }
                                }.padding()
                            }
                        }
                        .refreshable { await load() }
                    }
                }
            }
            .background(Brand.bg.ignoresSafeArea())
            .navigationDestination(isPresented: Binding(
                get: { route != nil },
                set: { if !$0 { route = nil } }
            )) {
                switch route {
                case .shop(let s): ShopView(shop: s)
                case .product(let r): ProductView(route: r)
                case .none: EmptyView()
                }
            }
            .navigationTitle("Yumurta")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showCityPicker = true } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "mappin.and.ellipse")
                            Text(session.cityName ?? "Город")
                            Image(systemName: "chevron.down").font(.caption2)
                        }.font(.subheadline)
                    }
                }
            }
            .sheet(isPresented: $showCityPicker) { cityPicker }
            .task { if loading { await load() } }
        }
    }

    // Показываем сетку категорий (магазины/услуги без выбранной категории).
    private var showGrid: Bool {
        (typeFilter == "store" || typeFilter == "service") && selectedCat == nil
    }

    // Сетка категорий: 3 карточки в ряд, иконка + название + счётчик.
    private var categoryGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
            ForEach(cats) { c in
                Button { openCat(c) } label: {
                    VStack(spacing: 6) {
                        Text(c.icon ?? "🏷️").font(.system(size: 30))
                        Text(c.name ?? "—").font(.caption).bold().foregroundColor(Brand.text)
                            .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                        if let n = c.count, n > 0 { Text("\(n)").font(.caption2).foregroundColor(.secondary) }
                    }
                    .frame(maxWidth: .infinity).frame(height: 104)
                    .padding(8).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
                }.buttonStyle(.plain)
            }
        }.padding()
    }

    // Отфильтрованный и отсортированный список
    private var displayedShops: [Shop] {
        var list = shops
        if openOnly { list = list.filter { $0.isOpen != false } }
        switch sortBy {
        case "rating": list.sort { ($0.rating ?? 0) > ($1.rating ?? 0) }
        case "cook": list.sort { ($0.avgCookTime ?? 99999) < ($1.avgCookTime ?? 99999) }
        case "reviews": list.sort { ($0.reviewsCount ?? 0) > ($1.reviewsCount ?? 0) }
        default: break
        }
        // Продвигаемые (Фаза 3.1) — первыми при любой сортировке.
        // Партиционирование, НЕ sort: Swift sort нестабилен, порядок внутри групп сохраняем.
        return list.filter { ($0.isPromoted ?? 0) == 1 } + list.filter { ($0.isPromoted ?? 0) != 1 }
    }
    private var sortLabel: String {
        switch sortBy {
        case "rating": return "По рейтингу"
        case "cook": return "Быстрее"
        case "reviews": return "Отзывы"
        default: return "Сортировка"
        }
    }
    // Панель «Открыто» + сортировка
    private var sortFilterBar: some View {
        HStack(spacing: 8) {
            Button { openOnly.toggle() } label: {
                HStack(spacing: 4) {
                    Image(systemName: openOnly ? "checkmark.circle.fill" : "circle")
                    Text("Открыто")
                }
                .font(.caption).fontWeight(.medium)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(openOnly ? Brand.accent.opacity(0.15) : Brand.card)
                .foregroundColor(openOnly ? Brand.accent : Brand.text)
                .clipShape(Capsule())
            }.buttonStyle(.plain)
            Spacer()
            Menu {
                Picker("Сортировка", selection: $sortBy) {
                    Text("По умолчанию").tag("default")
                    Text("По рейтингу").tag("rating")
                    Text("Быстрее готовят").tag("cook")
                    Text("Больше отзывов").tag("reviews")
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.arrow.down")
                    Text(sortLabel)
                }
                .font(.caption).fontWeight(.medium)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Brand.card).foregroundColor(Brand.accent).clipShape(Capsule())
            }
        }
        .padding(.horizontal).padding(.bottom, 8)
        .background(Brand.bg)
    }

    // Полоса фильтров (таблетки)
    private var filterBar: some View {
        HStack(spacing: 8) {
            filterPill("Все", "all")
            filterPill("Рестораны", "restaurant")
            filterPill("Магазины", "store")
            filterPill("Услуги", "service")
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Brand.bg)
    }

    private func filterPill(_ title: String, _ value: String) -> some View {
        Button {
            guard typeFilter != value else { return }
            typeFilter = value
            selectedCat = nil; selectedCatName = nil; cats = []; shops = []
            // Пересобираем секции «Заказать снова / Популярное / Для вас» под новый тип.
            Task { await loadSections() }
            Task { await loadShops() }
        } label: {
            Text(title)
                .font(.subheadline).fontWeight(.semibold)
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(typeFilter == value ? Brand.accent : Brand.card)
                .foregroundColor(typeFilter == value ? .white : Brand.text)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // Крупные города сверху (порядок задаёт сервер), фильтр по названию и региону.
    private var filteredCities: [City] {
        let q = citySearch.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return cities }
        return cities
            .filter { ($0.name ?? "").lowercased().contains(q) || ($0.region ?? "").lowercased().contains(q) }
            .sorted { ($0.name ?? "").lowercased().hasPrefix(q) && !(($1.name ?? "").lowercased().hasPrefix(q)) }
    }

    private var cityPicker: some View {
        NavigationStack {
            List(filteredCities) { c in
                Button {
                    session.cityId = c.id; session.cityName = c.name; showCityPicker = false
                    Task { await loadSections() }
                    Task { await loadShops() }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundColor(session.cityId == c.id ? Brand.accent : .secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.name ?? "—").foregroundColor(.primary)
                            if let r = c.region, !r.isEmpty {
                                Text(r).font(.caption).foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        if session.cityId == c.id {
                            Image(systemName: "checkmark").foregroundColor(Brand.accent)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Выберите город")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $citySearch, placement: .navigationBarDrawer(displayMode: .always), prompt: "Поиск города")
        }
    }

    private func load() async {
        loading = true; error = nil
        do {
            async let c: [City] = API.shared.list("api/v1/cities")
            async let b: [Banner] = API.shared.list("api/v1/banners")
            cities = try await c; banners = (try? await b) ?? []
            if session.cityId == nil, let first = cities.first { session.cityId = first.id; session.cityName = first.name }
            await loadShops()
            await loadSections()
        } catch { self.error = error.localizedDescription }
        loading = false
    }

    // Секции «Заказать снова» / «Популярное в городе» / «Для вас» — фильтруются по выбранному типу.
    // typeFilter "all" → без фильтра (как раньше); иначе ?type=store|restaurant|service
    // (сервер маппит в shops.type — контракт аддитивный). При ошибке/пустоте секция просто скрыта.
    private func loadSections() async {
        var q: [String: String] = [:]
        if let cid = session.cityId { q["city_id"] = String(cid) }
        if typeFilter != "all" { q["type"] = typeFilter }
        popular = (try? await API.shared.list("api/v1/popular", query: q)) ?? []
        if session.isLoggedIn {
            let orders: [Order] = (try? await API.shared.list("api/v1/orders", query: q)) ?? []
            recentOrders = Array(orders.prefix(6))
            if let rec: RecommendationsResp = try? await API.shared.get("api/v1/recommendations", query: q) {
                forYou = rec.popular ?? []
            } else { forYou = [] }
        } else { recentOrders = []; forYou = [] }
    }
    private func loadShops() async {
        do {
            if (typeFilter == "store" || typeFilter == "service") && selectedCat == nil {
                // Режим сетки категорий: грузим только непустые категории с counts.
                cats = try await API.shared.list("api/v1/org-categories/with-counts", query: ["type": typeFilter])
                shops = []
            } else if typeFilter == "store" || typeFilter == "service" {
                // Категория выбрана — грузим организации этой категории.
                var q: [String: String] = ["type": typeFilter]
                if let cid = selectedCat { q["category_id"] = String(cid) }
                if let city = session.cityId { q["city_id"] = String(city) }
                shops = try await API.shared.list("api/v1/organizations", query: q)
            } else if typeFilter == "restaurant" {
                var q: [String: String] = ["type": "restaurant"]
                if let city = session.cityId { q["city_id"] = String(city) }
                shops = try await API.shared.list("api/v1/organizations", query: q)
            } else {
                var q: [String: String] = [:]; if let cid = session.cityId { q["city_id"] = String(cid) }
                shops = try await API.shared.list("api/v1/shops", query: q)
            }
        } catch { self.error = error.localizedDescription }
    }

    private func openCat(_ c: OrgCategory) {
        selectedCat = c.id; selectedCatName = c.name
        Task { await loadShops() }
    }
    private func backToCats() {
        selectedCat = nil; selectedCatName = nil; shops = []
        Task { await loadShops() }
    }
}

struct ShopCard: View {
    let shop: Shop
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RemoteImage(path: shop.cover ?? shop.banner ?? shop.logo).frame(height: 150).frame(maxWidth: .infinity).clipped()
                .overlay(alignment: .topTrailing) {
                    // Бейдж «Реклама» (Фаза 3.1): обязателен для продвигаемых позиций.
                    if (shop.isPromoted ?? 0) == 1 {
                        Text("Реклама").font(.caption2).foregroundColor(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.black.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .padding(8)
                    }
                }
            HStack(spacing: 12) {
                RemoteImage(path: shop.logo).frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(shop.name ?? "—").font(.headline).lineLimit(1)
                    HStack(spacing: 8) {
                        if let r = shop.rating { Label(String(format: "%.1f", r), systemImage: "star.fill").font(.caption).foregroundColor(.orange) }
                        if let t = shop.deliveryTime { Text(t).font(.caption).foregroundColor(.secondary) }
                        if let cat = shop.category { Text(cat).font(.caption).foregroundColor(.secondary) }
                    }
                    if let addr = shop.address, !addr.isEmpty {
                        Label(addr, systemImage: "mappin.and.ellipse").font(.caption).foregroundColor(.secondary).lineLimit(1)
                    }
                }
                Spacer()
            }.padding(12)
        }
        .background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }
}
