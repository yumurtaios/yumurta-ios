import SwiftUI

struct HomeView: View {
    @EnvironmentObject var session: Session
    @State private var cities: [City] = []
    @State private var banners: [Banner] = []
    @State private var shops: [Shop] = []
    @State private var loading = true
    @State private var error: String?
    @State private var showCityPicker = false
    @State private var typeFilter: String? = nil

    var body: some View {
        NavigationStack {
            Group {
                if loading { LoadingView() }
                else if let e = error { ErrorBox(message: e) { Task { await load() } } }
                else {
                    ScrollView {
                        NavigationLink(value: CatalogRoute()) {
                            HStack(spacing: 12) {
                                Image(systemName: "square.grid.2x2.fill").foregroundColor(.white)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Каталог").font(.headline).foregroundColor(.white)
                                    Text("Все товары и услуги города").font(.caption).foregroundColor(.white.opacity(0.9))
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").foregroundColor(.white)
                            }
                            .padding(14).background(Brand.accent).clipShape(RoundedRectangle(cornerRadius: 16))
                            .padding(.horizontal).padding(.top, 8)
                        }.buttonStyle(.plain)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                homeChip("Все", "square.grid.2x2", nil)
                                homeChip("Рестораны", "fork.knife", "restaurant")
                                homeChip("Магазины", "bag", "shop")
                                homeChip("Услуги", "scissors", "storefront")
                            }.padding(.horizontal)
                        }.padding(.top, 10)
                        if !banners.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(banners) { b in
                                        RemoteImage(path: b.image).frame(width: 300, height: 140)
                                            .clipShape(RoundedRectangle(cornerRadius: 16))
                                    }
                                }.padding(.horizontal)
                            }.padding(.top, 8)
                        }
                        LazyVStack(spacing: 14) {
                            ForEach(shops) { shop in
                                NavigationLink(value: shop) { ShopCard(shop: shop) }.buttonStyle(.plain)
                            }
                        }.padding()
                    }
                    .refreshable { await load() }
                }
            }
            .background(Brand.bg.ignoresSafeArea())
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
            .navigationDestination(for: Shop.self) { ShopView(shop: $0) }
            .navigationDestination(for: CatalogRoute.self) { _ in CatalogView() }
            .navigationDestination(for: ProductRoute.self) { ProductView(route: $0) }
            .sheet(isPresented: $showCityPicker) { cityPicker }
            .task { if loading { await load() } }
        }
    }

    private func homeChip(_ title: String, _ icon: String, _ type: String?) -> some View {
        Button {
            typeFilter = type
            Task { await loadShops() }
        } label: {
            Label(title, systemImage: icon).font(.subheadline).bold()
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(typeFilter == type ? Brand.accent : Brand.card)
                .foregroundColor(typeFilter == type ? .white : Brand.text)
                .clipShape(Capsule())
        }
    }

    private var cityPicker: some View {
        NavigationStack {
            List(cities) { c in
                Button {
                    session.cityId = c.id; session.cityName = c.name; showCityPicker = false
                    Task { await loadShops() }
                } label: {
                    HStack { Text(c.name ?? "—"); Spacer()
                        if session.cityId == c.id { Image(systemName: "checkmark").foregroundColor(Brand.accent) } }
                }
            }.navigationTitle("Выберите город")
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
        } catch { self.error = error.localizedDescription }
        loading = false
    }
    private func loadShops() async {
        do {
            var q: [String: String] = [:]; if let cid = session.cityId { q["city_id"] = String(cid) }
            if let t = typeFilter { q["type"] = t }
            shops = try await API.shared.list("api/v1/shops", query: q)
        } catch { self.error = error.localizedDescription }
    }
}

struct ShopCard: View {
    let shop: Shop
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RemoteImage(path: shop.cover ?? shop.banner ?? shop.logo).frame(height: 150).frame(maxWidth: .infinity).clipped()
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

struct CatalogRoute: Hashable {}
