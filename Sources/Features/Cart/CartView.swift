import SwiftUI

struct CartView: View {
    @EnvironmentObject var cart: Cart
    @EnvironmentObject var session: Session
    @State private var showCheckout = false
    @State private var showAuth = false
    @State private var shop: ShopDetail?
    private var fee: Double { Fees.service(subtotal: cart.total, shop: shop) }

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
                                        Button { cart.dec(line.key) } label: { Image(systemName: "minus.circle.fill").font(.title3) }
                                        Text("\(line.qty)").bold().frame(minWidth: 22)
                                        Button { cart.inc(line.key) } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                                    }.buttonStyle(.plain).foregroundColor(Brand.accent)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Корзина")
            .safeAreaInset(edge: .bottom) {
                if !cart.isEmpty {
                    VStack(spacing: 8) {
                        if fee > 0 {
                            HStack { Text("Сервисный сбор").foregroundColor(.secondary); Spacer(); Text(Money.rub(fee)).foregroundColor(.secondary) }.font(.subheadline)
                        }
                        Button {
                            if session.isLoggedIn { showCheckout = true } else { showAuth = true }
                        } label: {
                            HStack { Text("Оформить"); Spacer(); Text(Money.rub(cart.total + fee)) }
                                .bold().frame(maxWidth: .infinity).padding()
                                .background(Brand.accent).foregroundColor(.white).clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }.padding().background(.bar)
                }
            }
            .sheet(isPresented: $showCheckout) { CheckoutView() }
            .sheet(isPresented: $showAuth) { AuthView() }
            .task(id: cart.shopSlug) {
                if let slug = cart.shopSlug { shop = try? await API.shared.get("api/v1/shops/\(slug)") }
            }
        }
    }
}
