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

    var body: some View {
        Group {
            if loading { LoadingView() }
            else if let e = error { ErrorBox(message: e) { Task { await load() } } }
            else {
                ScrollView {
                    RemoteImage(path: detail?.cover ?? detail?.banner ?? shop.cover ?? shop.banner ?? shop.logo).frame(height: 180).frame(maxWidth: .infinity).clipped()
                    VStack(alignment: .leading, spacing: 8) {
                        Text(detail?.name ?? shop.name ?? "—").font(.title2).bold()
                        if let d = detail?.description, !d.isEmpty { Text(d).font(.subheadline).foregroundColor(.secondary) }
                        HStack(spacing: 14) {
                            if let r = detail?.rating ?? shop.rating { Label(String(format: "%.1f", r), systemImage: "star.fill").foregroundColor(.orange) }
                            if let t = detail?.deliveryTime ?? shop.deliveryTime { Label(t, systemImage: "clock") }
                            if let m = detail?.minOrder, m > 0 { Text("от \(Money.rub(m))") }
                        }.font(.caption).foregroundColor(.secondary)
                    }.padding()

                    if let cats = detail?.categories, !cats.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                catChip("Всё", 0)
                                ForEach(cats) { c in catChip(c.name ?? "—", c.id) }
                            }.padding(.horizontal)
                        }
                    }
                    LazyVStack(spacing: 12) {
                        ForEach(shownProducts) { p in
                            NavigationLink(value: ProductRoute(id: p.id, shopId: shop.id, shopName: detail?.name ?? shop.name)) {
                                ProductRow(product: p)
                            }.buttonStyle(.plain)
                        }
                    }.padding()
                }
            }
        }
        .navigationTitle(shop.name ?? "Заведение").navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: ProductRoute.self) { ProductView(route: $0) }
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

    private var shownProducts: [Product] { selectedCat == 0 ? products : products.filter { $0.categoryId == selectedCat } }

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
        } catch { self.error = error.localizedDescription }
        if let favs: [Shop] = try? await API.shared.list("api/v1/favorites") {
            isFavorite = favs.contains { $0.id == shop.id }
        }
        loading = false
    }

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
