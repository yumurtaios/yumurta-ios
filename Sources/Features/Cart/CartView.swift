import SwiftUI

struct CartView: View {
    @EnvironmentObject var cart: Cart
    @EnvironmentObject var session: Session
    @State private var showCheckout = false
    @State private var showAuth = false
    @State private var shop: ShopDetail?
    @State private var upsell: [Product] = []
    private var fee: Double { Fees.service(subtotal: cart.total, shop: shop) }
    private var minOrder: Double { shop?.minOrder ?? 0 }
    private var belowMin: Bool { minOrder > 0 && cart.total < minOrder }
    // Рекомендации к заказу за вычетом того, что уже в корзине.
    private var upsellRecs: [Product] {
        let have = Set(cart.lines.map { $0.productId })
        return upsell.filter { !have.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if cart.isEmpty {
                    EmptyBox(icon: "🛒", title: "Корзина пуста", subtitle: "Выберите блюда в каталоге")
                } else {
                    List {
                        if let name = cart.shopName {
                            Section { Label(name, systemImage: "storefront") }
                        }
                        Section {
                            ForEach(cart.lines) { line in
                                HStack(spacing: 12) {
                                    NavigationLink {
                                        ProductView(route: ProductRoute(id: line.productId, shopId: cart.shopId, shopName: cart.shopName))
                                    } label: {
                                        HStack(spacing: 12) {
                                            RemoteImage(path: line.photo).frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 10))
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(line.name).font(.subheadline).bold().foregroundColor(Brand.text)
                                                if !line.modsLabel.isEmpty { Text(line.modsLabel).font(.caption).foregroundColor(.secondary) }
                                                Text(Money.rub(line.unitPrice)).font(.caption).foregroundColor(.secondary)
                                            }
                                            Spacer()
                                        }
                                    }.buttonStyle(.plain)
                                    HStack(spacing: 14) {
                                        Button { cart.dec(line.key) } label: { Image(systemName: "minus.circle.fill").font(.title3) }.accessibilityLabel("Уменьшить количество")
                                        Text(fmtQty(line.qty, line.unit)).bold().frame(minWidth: 22)
                                        Button { cart.inc(line.key) } label: { Image(systemName: "plus.circle.fill").font(.title3) }.accessibilityLabel("Увеличить количество")
                                    }.buttonStyle(.plain).foregroundColor(Brand.accent)
                                }
                            }
                        }
                        if !upsellRecs.isEmpty {
                            Section("Часто берут к заказу") {
                                CartUpsellRow(products: upsellRecs, shopId: cart.shopId, shopName: cart.shopName)
                                    .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Корзина")
            .toolbar {
                if !cart.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Очистить", role: .destructive) { Haptics.warning(); cart.clear() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !cart.isEmpty {
                    VStack(spacing: 8) {
                        if fee > 0 {
                            HStack { Text("Сервисный сбор").foregroundColor(.secondary); Spacer(); Text(Money.rub(fee)).foregroundColor(.secondary) }.font(.subheadline)
                        }
                        if belowMin {
                            VStack(spacing: 4) {
                                HStack {
                                    Text("До минимального заказа: \(Money.rub(minOrder - cart.total))").font(.caption).foregroundColor(.secondary)
                                    Spacer()
                                    Text("мин. \(Money.rub(minOrder))").font(.caption).foregroundColor(.secondary)
                                }
                                ProgressView(value: min(cart.total / max(minOrder, 1), 1.0)).tint(Brand.accent)
                            }
                        }
                        Button {
                            if session.isLoggedIn { showCheckout = true } else { showAuth = true }
                        } label: {
                            HStack {
                                Text(belowMin ? "Минимум \(Money.rub(minOrder))" : "Оформить")
                                Spacer()
                                if !belowMin { Text(Money.rub(cart.total + fee)) }
                            }
                            .bold().frame(maxWidth: .infinity).padding()
                            .background(belowMin ? Color.gray : Brand.accent).foregroundColor(.white).clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .disabled(belowMin)
                    }.padding().background(.bar)
                }
            }
            .sheet(isPresented: $showCheckout) { CheckoutView() }
            .sheet(isPresented: $showAuth) { AuthView() }
            .task(id: cart.shopSlug) {
                if let slug = cart.shopSlug { shop = try? await API.shared.get("api/v1/shops/\(slug)") }
            }
            .task(id: cart.lines.first?.productId) {
                guard let pid = cart.lines.first?.productId else { upsell = []; return }
                upsell = (try? await API.shared.list("api/v1/products/\(pid)/recommended")) ?? []
            }
        }
    }
}

// Горизонтальная лента рекомендаций к заказу. Вынесено отдельно — облегчает тайп-чекер CartView.
private struct CartUpsellRow: View {
    let products: [Product]
    let shopId: Int?
    let shopName: String?
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(products) { p in
                    NavigationLink {
                        ProductView(route: ProductRoute(id: p.id, shopId: p.shopId ?? shopId, shopName: shopName))
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            RemoteImage(path: p.photo).frame(width: 116, height: 88).clipped().clipShape(RoundedRectangle(cornerRadius: 10))
                            Text(p.name ?? "—").font(.caption).foregroundColor(Brand.text).lineLimit(2).frame(width: 116, alignment: .leading)
                            Text(Money.rub(p.price)).font(.caption).bold().foregroundColor(Brand.accent)
                        }.frame(width: 116)
                    }.buttonStyle(.plain)
                }
            }.padding(.vertical, 4)
        }
    }
}
