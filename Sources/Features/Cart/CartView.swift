import SwiftUI

struct CartView: View {
    @EnvironmentObject var cart: Cart
    @EnvironmentObject var session: Session
    @State private var showCheckout = false
    @State private var showAuth = false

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
                                    RemoteImage(path: line.photo).frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 10))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(line.name).font(.subheadline).bold()
                                        if !line.modsLabel.isEmpty { Text(line.modsLabel).font(.caption).foregroundColor(.secondary) }
                                        Text(Money.rub(line.unitPrice)).font(.caption).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Stepper(value: Binding(get: { line.qty },
                                        set: { $0 > line.qty ? cart.inc(line.key) : cart.dec(line.key) }),
                                        in: 0...99) { Text("\(line.qty)").bold() }
                                        .labelsHidden().fixedSize()
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Корзина")
            .safeAreaInset(edge: .bottom) {
                if !cart.isEmpty {
                    Button {
                        if session.isLoggedIn { showCheckout = true } else { showAuth = true }
                    } label: {
                        HStack { Text("Оформить"); Spacer(); Text(Money.rub(cart.total)) }
                            .bold().frame(maxWidth: .infinity).padding()
                            .background(Brand.accent).foregroundColor(.white).clipShape(RoundedRectangle(cornerRadius: 14))
                    }.padding().background(.bar)
                }
            }
            .sheet(isPresented: $showCheckout) { CheckoutView() }
            .sheet(isPresented: $showAuth) { AuthView() }
        }
    }
}
