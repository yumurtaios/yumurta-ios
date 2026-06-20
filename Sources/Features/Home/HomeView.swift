import SwiftUI

struct HomeView: View {
    @EnvironmentObject var session: Session
    @State private var cities: [City] = []
    @State private var banners: [Banner] = []
    @State private var shops: [Shop] = []
    @State private var loading = true
    @State private var error: String?
    @State private var showCityPicker = false
    @State private var pushedShop: Shop?
    @State private var typeFilter = "all"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Фиксированная полоса фильтра НАД списком — отдельная зона нажатия,
                // не пересекается с карточками заведений.
                filterBar
                Group {
                    if loading { LoadingView() }
                    else if let e = error { ErrorBox(message: e) { Task { await load() } } }
                    else {
                        ScrollView {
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
                                    Button { pushedShop = shop } label: { ShopCard(shop: shop) }
                                        .buttonStyle(.plain)
                                }
                            }.padding()
                        }
                        .refreshable { await load() }
                    }
                }
            }
            .background(Brand.bg.ignoresSafeArea())
            .navigationDestination(isPresented: Binding(
                get: { pushedShop != nil },
                set: { if !$0 { pushedShop = nil } }
            )) { if let s = pushedShop { ShopView(shop: s) } }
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

    // Полоса фильтров (таблетки)
    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterPill("Все", "all")
                filterPill("Рестораны", "restaurant")
                filterPill("Магазины", "shop")
                filterPill("Услуги", "storefront")
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .background(Brand.bg)
    }

    private func filterPill(_ title: String, _ value: String) -> some View {
        Button {
            guard typeFilter != value else { return }
            typeFilter = value
            Task { await loadShops() }
        } label: {
            Text(title)
                .font(.subheadline).fontWeight(.semibold)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(typeFilter == value ? Brand.accent : Brand.card)
                .foregroundColor(typeFilter == value ? .white : Brand.text)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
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
            if typeFilter != "all" { q["type"] = typeFilter }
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
