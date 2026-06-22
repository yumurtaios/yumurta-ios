import SwiftUI

struct ShopView: View {
    let shop: Shop
    @State private var detail: ShopDetail?
    @State private var products: [Product] = []
    @State private var selectedCat: Int = 0
    @State private var loading = true
    @State private var error: String?
    @State private var complaintOpen = false
    @State private var complaintText = ""
    @State private var complaintDone = false
    @State private var isFavorite = false
    @State private var services: [ServiceItem] = []
    @State private var showDetails = false
    @State private var productQuery = ""
    @State private var pushedProduct: ProductRoute?
    @Environment(\.openURL) private var openURL

    /// Баннер для шапки (первая непустая картинка).
    private var bannerPath: String? {
        [detail?.cover, detail?.banner, shop.cover, shop.banner, detail?.logo, shop.logo]
            .compactMap { $0 }.first { !$0.isEmpty }
    }
    /// Логотип заведения.
    private var logoPath: String? {
        [detail?.logo, shop.logo].compactMap { $0 }.first { !$0.isEmpty }
    }

    var body: some View {
        Group {
            if loading { ProductGridSkeleton() }
            else if let e = error { ErrorBox(message: e) { Task { await load() } } }
            else {
                ScrollView {
                    RemoteImage(path: bannerPath).frame(height: 170).frame(maxWidth: .infinity).clipped()
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .center, spacing: 14) {
                            if let lp = logoPath {
                                RemoteImage(path: lp)
                                    .frame(width: 66, height: 66)
                                    .background(Color.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.08), lineWidth: 1))
                                    .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                            }
                            Text(detail?.name ?? shop.name ?? "—").font(.title2).bold().lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        if let d = detail?.description, !d.isEmpty { Text(d).font(.subheadline).foregroundColor(.secondary) }
                        HStack(spacing: 14) {
                            if let r = detail?.rating ?? shop.rating { Label(String(format: "%.1f", r), systemImage: "star.fill").foregroundColor(.orange) }
                            if let t = detail?.deliveryTime ?? shop.deliveryTime { Label(t, systemImage: "clock") }
                            if let m = detail?.minOrder, m > 0 { Text("от \(Money.rub(m))") }
                        }.font(.caption).foregroundColor(.secondary)
                    }.padding()

                    VStack(alignment: .leading, spacing: 10) {
                        if let addr = detail?.address, !addr.isEmpty {
                            Button { openRoute() } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "mappin.and.ellipse").foregroundColor(Brand.accent)
                                    Text(addr).foregroundColor(Brand.text).multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        if let phone = detail?.phone, !phone.isEmpty {
                            Button { if let u = URL(string: "tel://" + phone.filter { $0.isNumber || $0 == "+" }) { openURL(u) } } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "phone.fill").foregroundColor(Brand.accent)
                                    Text(phone).foregroundColor(Brand.text); Spacer(minLength: 0)
                                }
                            }
                        }
                        if let hrs = detail?.hours, !hrs.isEmpty {
                            Button { withAnimation { showDetails.toggle() } } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "clock")
                                    Text(showDetails ? "Скрыть график работы" : "Подробнее")
                                    Image(systemName: showDetails ? "chevron.up" : "chevron.down").font(.caption2)
                                }.font(.subheadline).foregroundColor(Brand.accent)
                            }
                        }
                        if showDetails, let hrs = detail?.hours, !hrs.isEmpty {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "clock").foregroundColor(Brand.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    ForEach(hrs) { h in
                                        HStack(spacing: 8) {
                                            Text(Self.dayName(h.dayOfWeek)).foregroundColor(.secondary).frame(width: 32, alignment: .leading)
                                            if (h.isClosed ?? 0) == 1 { Text("выходной").foregroundColor(.secondary) }
                                            else { Text(Self.hm(h.openTime) + " – " + Self.hm(h.closeTime)).foregroundColor(Brand.text) }
                                        }.font(.caption)
                                    }
                                }
                            }
                        }
                        if let addr = detail?.address, !addr.isEmpty {
                            Button { openRoute() } label: {
                                Label("Построить маршрут", systemImage: "location.fill")
                                    .font(.subheadline).bold().frame(maxWidth: .infinity).padding(.vertical, 10)
                                    .background(Brand.accent).foregroundColor(.white).clipShape(Capsule())
                            }
                        }
                    }.padding(.horizontal).padding(.bottom, 4)

                    if !services.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("УСЛУГИ").font(.caption).bold().foregroundColor(.secondary).padding(.horizontal)
                            ForEach(services) { s in
                                NavigationLink { SlotsView(service: s) } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(s.name ?? "—").font(.headline).foregroundColor(Brand.text)
                                            if let dm = s.durationMin { Text("\(dm) мин").font(.caption).foregroundColor(.secondary) }
                                        }
                                        Spacer(minLength: 0)
                                        Text(Money.rub(s.price)).bold().foregroundColor(Brand.text)
                                        Text("Записаться").font(.caption).bold().foregroundColor(.white)
                                            .padding(.horizontal, 12).padding(.vertical, 6).background(Brand.accent).clipShape(Capsule())
                                    }
                                    .padding(12).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
                                }.buttonStyle(.plain).padding(.horizontal)
                            }
                        }
                    }

                    if products.count > 8 {
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                            TextField("Поиск по меню", text: $productQuery)
                            if !productQuery.isEmpty {
                                Button { productQuery = "" } label: { Image(systemName: "xmark.circle.fill").foregroundColor(.secondary) }
                            }
                        }
                        .padding(10).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                    }
                    if let cats = detail?.categories, !cats.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                catChip("Всё", 0)
                                ForEach(cats) { c in catChip(c.name ?? "—", c.id) }
                            }.padding(.horizontal)
                        }
                    }
                    if shownProducts.isEmpty && !productQuery.isEmpty {
                        Text("Ничего не найдено").foregroundColor(.secondary).padding()
                    }
                    LazyVStack(spacing: 12) {
                        ForEach(shownProducts) { p in
                            Button { pushedProduct = ProductRoute(id: p.id, shopId: shop.id, shopName: detail?.name ?? shop.name) } label: {
                                ProductRow(product: p)
                            }.buttonStyle(.plain)
                        }
                    }.padding()
                }
            }
        }
        .background(Brand.bg.ignoresSafeArea())
        .navigationTitle(shop.name ?? "Заведение").navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: Binding(
            get: { pushedProduct != nil },
            set: { if !$0 { pushedProduct = nil } }
        )) { if let r = pushedProduct { ProductView(route: r) } }
        .toolbar {
            if let slug = shop.slug {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { BookingView(shopSlug: slug, shopName: detail?.name ?? shop.name) } label: { Image(systemName: "calendar.badge.plus") }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { toggleFavorite() } label: { Image(systemName: isFavorite ? "heart.fill" : "heart").foregroundColor(Brand.accent) }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let slug = shop.slug {
                        NavigationLink { ReviewsView(slug: slug, shopName: detail?.name ?? shop.name) } label: { Label("Отзывы", systemImage: "star.bubble") }
                    }
                    Button(role: .destructive) { complaintOpen = true } label: { Label("Пожаловаться", systemImage: "flag") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .alert("Пожаловаться на заведение", isPresented: $complaintOpen) {
            TextField("Опишите проблему", text: $complaintText)
            Button("Отправить") { Task { await sendComplaint() } }
            Button("Отмена", role: .cancel) { complaintText = "" }
        } message: { Text("Опишите проблему — модерация рассмотрит обращение.") }
        .alert("Жалоба отправлена", isPresented: $complaintDone) { Button("OK", role: .cancel) {} }
        .task { if loading { await load() } }
    }

    private var shownProducts: [Product] {
        var list = selectedCat == 0 ? products : products.filter { $0.categoryId == selectedCat }
        let q = productQuery.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty { list = list.filter { ($0.name ?? "").lowercased().contains(q) } }
        return list
    }

    private func catChip(_ title: String, _ id: Int) -> some View {
        Button { selectedCat = id } label: {
            Text(title).font(.subheadline).bold()
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(selectedCat == id ? Brand.accent : Brand.card)
                .foregroundColor(selectedCat == id ? .white : Brand.text)
                .clipShape(Capsule())
        }
    }

    private func sendComplaint() async {
        let t = complaintText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        try? await API.shared.postVoid("api/v1/complaints", body: ComplaintBody(targetType: "shop", targetId: shop.id, reason: t))
        complaintText = ""; complaintDone = true
    }

    private func load() async {
        guard let slug = shop.slug else { error = "Нет данных заведения"; loading = false; return }
        loading = true; error = nil
        do {
            async let d: ShopDetail = API.shared.get("api/v1/shops/\(slug)")
            async let p: [Product] = API.shared.list("api/v1/shops/\(slug)/products")
            detail = try await d; products = try await p
            Track.viewShop(id: shop.id, name: detail?.name)
        } catch { self.error = error.localizedDescription }
        loading = false
        // Избранное и услуги догружаем в фоне, не задерживая показ экрана
        Task { @MainActor in
            if let favs: [Shop] = try? await API.shared.list("api/v1/favorites") {
                isFavorite = favs.contains { $0.id == shop.id }
            }
        }
        Task { @MainActor in
            if let r: ServicesResponse = try? await API.shared.get("api/v1/shops/\(slug)/services") {
                services = r.services ?? []
            }
        }
    }

    private func openRoute() {
        let url: URL?
        if let lat = detail?.lat, let lng = detail?.lng {
            url = URL(string: "https://yandex.ru/maps/?rtext=~\(lat),\(lng)&rtt=auto")
        } else {
            let addr = detail?.address ?? shop.name ?? ""
            let q = addr.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            url = URL(string: "https://yandex.ru/maps/?text=\(q)")
        }
        if let url = url { openURL(url) }
    }

    static func dayName(_ d: Int?) -> String {
        let n = ["", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
        guard let d = d, d >= 1, d <= 7 else { return "" }
        return n[d]
    }
    static func hm(_ t: String?) -> String { String((t ?? "").prefix(5)) }

    private func toggleFavorite() {
        let now = !isFavorite
        isFavorite = now   // оптимистично
        Task {
            do {
                if now { try await API.shared.postVoid("api/v1/favorites/\(shop.id)") }
                else { try await API.shared.deleteVoid("api/v1/favorites/\(shop.id)") }
            } catch { isFavorite = !now }   // откат
        }
    }
}

struct ProductRow: View {
    let product: Product
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(product.name ?? "—").font(.headline).foregroundColor(Brand.text)
                if let d = product.description, !d.isEmpty { Text(d).font(.caption).foregroundColor(.secondary).lineLimit(2) }
                HStack(spacing: 6) {
                    Text(Money.rub(product.price)).bold().foregroundColor(Brand.text)
                    if let old = product.oldPrice, old > (product.price ?? 0) {
                        Text(Money.rub(old)).font(.caption).strikethrough().foregroundColor(.secondary)
                    }
                }
            }
            Spacer()
            RemoteImage(path: product.photo).frame(width: 88, height: 88).clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .padding(12).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
