import SwiftUI

private struct OrderItemBody: Encodable { let productId: Int; let qty: Int; let modifiers: [Int]?
    enum CodingKeys: String, CodingKey { case productId = "product_id", qty, modifiers } }
private struct OrderBody: Encodable {
    let shopId: Int; let items: [OrderItemBody]; let deliveryType: String
    let paymentType: String; let address: String?; let comment: String?
    enum CodingKeys: String, CodingKey {
        case shopId = "shop_id", items, deliveryType = "delivery_type", paymentType = "payment_type", address, comment
    }
}

struct CheckoutView: View {
    @EnvironmentObject var cart: Cart
    @Environment(\.dismiss) var dismiss
    @State private var addresses: [Address] = []
    @State private var selectedAddress: Int?
    @State private var manualAddress = ""
    @State private var delivery = "delivery"
    @State private var payment = "cash"
    @State private var shop: ShopDetail?
    private var fee: Double { Fees.service(subtotal: cart.total, shop: shop) }
    @State private var comment = ""
    @State private var placing = false
    @State private var error: String?
    @State private var result: OrderCreateResult?
    @State private var scheduledOn = false
    @State private var scheduledTime = Date()

    var body: some View {
        NavigationStack {
            if let r = result {
                VStack(spacing: 16) {
                    Text("🎉").font(.system(size: 64))
                    Text("Заказ оформлен!").font(.title2).bold()
                    Text("№ \(r.dailyNumber ?? r.id ?? 0)").font(.largeTitle).bold().foregroundColor(Brand.accent)
                    Button("Готово") { dismiss() }.buttonStyle(.borderedProminent).tint(Brand.accent)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Form {
                    Section("Способ получения") {
                        Picker("", selection: $delivery) {
                            Text("Доставка").tag("delivery"); Text("Самовывоз").tag("pickup")
                        }.pickerStyle(.segmented)
                    }
                    if delivery == "delivery" {
                        Section("Адрес") {
                            ForEach(addresses) { a in
                                Button {
                                    selectedAddress = a.id; manualAddress = a.display
                                } label: {
                                    HStack { Text(a.display.isEmpty ? "Адрес" : a.display).foregroundColor(Brand.text); Spacer()
                                        if selectedAddress == a.id { Image(systemName: "checkmark").foregroundColor(Brand.accent) } }
                                }
                            }
                            TextField("Новый адрес", text: $manualAddress, axis: .vertical)
                        }
                    }
                    Section("Оплата") {
                        Picker("", selection: $payment) {
                            Text("Наличные").tag("cash"); Text("Картой").tag("card_courier")
                        }.pickerStyle(.segmented)
                    }
                    Section("Время") {
                        Toggle("Доставка ко времени", isOn: $scheduledOn)
                        if scheduledOn {
                            DatePicker("Время", selection: $scheduledTime, displayedComponents: .hourAndMinute)
                        }
                    }
                    Section("Комментарий") { TextField("Пожелания к заказу", text: $comment, axis: .vertical) }
                    Section("Итого") {
                        HStack { Text("Товары"); Spacer(); Text(Money.rub(cart.total)).foregroundColor(.secondary) }
                        if fee > 0 { HStack { Text("Сервисный сбор"); Spacer(); Text(Money.rub(fee)).foregroundColor(.secondary) } }
                        HStack { Text("К оплате").bold(); Spacer(); Text(Money.rub(cart.total + fee)).bold() }
                    }
                    if let e = error { Text(e).foregroundColor(Brand.red).font(.footnote) }
                    Section {
                        Button(action: place) {
                            HStack { Spacer()
                                if placing { ProgressView() } else { Text("Заказать — \(Money.rub(cart.total + fee))").bold() }
                                Spacer() }
                        }.disabled(placing)
                    }
                }
                .navigationTitle("Оформление")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
                .task {
                    await loadAddresses()
                    if let slug = cart.shopSlug { shop = try? await API.shared.get("api/v1/shops/\(slug)") }
                }
            }
        }
    }

    private func loadAddresses() async {
        do { addresses = try await API.shared.list("api/v1/profile/addresses")
            if let def = addresses.first(where: { $0.isDefaultBool }) ?? addresses.first {
                selectedAddress = def.id; manualAddress = def.display
            }
        } catch {}
    }

    private func place() {
        guard let shopId = cart.shopId else { error = "Корзина пуста"; return }
        placing = true; error = nil
        let items = cart.lines.map { OrderItemBody(productId: $0.productId, qty: $0.qty, modifiers: $0.modifierIds.isEmpty ? nil : $0.modifierIds) }
        var fullComment = comment
        if scheduledOn {
            let f = DateFormatter(); f.dateFormat = "HH:mm"
            let prefix = "Ко времени: \(f.string(from: scheduledTime))"
            fullComment = comment.isEmpty ? prefix : (prefix + "\n" + comment)
        }
        let body = OrderBody(shopId: shopId, items: items, deliveryType: delivery, paymentType: payment,
                             address: delivery == "delivery" ? manualAddress : nil,
                             comment: fullComment.isEmpty ? nil : fullComment)
        Task {
            do {
                let r: OrderCreateResult = try await API.shared.post("api/v1/orders", body: body)
                await MainActor.run {
                    Haptics.success()
                    let sName = cart.shopName ?? ""
                    if #available(iOS 16.1, *) {
                        LiveActivityManager.start(orderId: r.id ?? 0, orderNumber: r.dailyNumber ?? r.id ?? 0, shopName: sName, status: "accepted")
                    }
                    cart.clear(); result = r; placing = false; AppReview.recordOrderAndMaybeAsk()
                }
            } catch { await MainActor.run { Haptics.error(); self.error = error.localizedDescription; placing = false } }
        }
    }
}
