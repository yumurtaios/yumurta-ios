import SwiftUI

private struct OrderItemBody: Encodable { let productId: Int; let qty: Double; let modifiers: [Int]?
    enum CodingKeys: String, CodingKey { case productId = "product_id", qty, modifiers } }
private struct OrderBody: Encodable {
    let shopId: Int; let items: [OrderItemBody]; let deliveryType: String
    let paymentType: String; let address: String?; let comment: String?
    let deliveryPrice: Double?; let tableNumber: String?
    let tip: Double?; let promoCode: String?; let spendPoints: Double?
    let spendAll: Bool?
    let lat: Double?; let lng: Double?
    enum CodingKeys: String, CodingKey {
        case shopId = "shop_id", items, deliveryType = "delivery_type", paymentType = "payment_type",
             address, comment, deliveryPrice = "delivery_price", tableNumber = "table_number",
             tip, promoCode = "promo_code", spendPoints = "spend_points", spendAll = "spend_points_all", lat, lng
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
    @Environment(\.openURL) private var openURL
    @State private var payLink: PayLink?   // страница оплаты во встроенном браузере (Фаза 2.9)
    @State private var shop: ShopDetail?
    private var fee: Double { Fees.service(subtotal: cart.total, shop: shop) }
    @State private var comment = ""
    @State private var placing = false
    @State private var error: String?
    @State private var result: OrderCreateResult?
    @State private var scheduledOn = false
    @State private var scheduledTime = Date()
    @State private var tip: Double = 0
    @State private var promoInput = ""
    @State private var promoApplied: String?
    @State private var promoDiscount: Double = 0
    @State private var promoError: String?
    @State private var checkingPromo = false
    @State private var quote: DeliveryQuote?
    @State private var addrLat: Double?
    @State private var addrLng: Double?
    @State private var addrSuggestions: [AddrSuggest] = []
    @State private var suggestTask: Task<Void, Never>?
    @State private var suppressSuggest = false
    @State private var tableNumber = ""
    // Доп. поля адреса (по желанию). Город — из выбранного, клиент не вводит.
    @State private var apartment = ""
    @State private var entrance = ""
    @State private var floor = ""
    @State private var intercom = ""
    private var cityName: String { Session.shared.cityName ?? "" }
    // Движок акций/баллов
    @State private var promoPreview: PromoPreview?
    @State private var spendAll: Bool = false

    /// Стоимость доставки берётся ТОЛЬКО из серверного расчёта по адресу
    /// (зона определяется на сервере скрыто). До выбора адреса / при недоступности — 0.
    private var deliveryCost: Double {
        guard delivery == "delivery" else { return 0 }
        if let q = quote, q.available { return q.deliveryPrice ?? 0 }
        return 0
    }

    // Серверный расчёт доставки по координатам адреса.
    // shop_id берём из корзины (всегда доступен), НЕ из загрузки карточки магазина —
    // иначе при не загруженной карточке расчёт молча пропускался и доставка показывалась «бесплатно».
    private func quoteDelivery() async {
        guard delivery == "delivery", let la = addrLat, let lo = addrLng, let sid = cart.shopId else { return }
        struct Q: Encodable { let shop_id: Int; let lat: Double; let lng: Double; let subtotal: Double }
        quote = try? await API.shared.post("api/v1/delivery/quote", body: Q(shop_id: sid, lat: la, lng: lo, subtotal: cart.total))
    }

    // Подсказки адреса (Dadata через сервер). Дебаунс 300 мс.
    private func scheduleSuggest(_ text: String) {
        suggestTask?.cancel()
        if suppressSuggest { suppressSuggest = false; addrSuggestions = []; return }
        let q = text.trimmingCharacters(in: .whitespaces)
        guard q.count >= 3 else { addrSuggestions = []; return }
        // Подсказки в пределах выбранного города — город подставляем сами.
        let query = cityName.isEmpty ? q : "\(cityName), \(q)"
        suggestTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if Task.isCancelled { return }
            let res: [AddrSuggest] = (try? await API.shared.get("api/address/suggest", query: ["q": query])) ?? []
            if Task.isCancelled { return }
            await MainActor.run { addrSuggestions = res }
        }
    }
    // Выбор подсказки: подставляем адрес, координаты, считаем доставку.
    private func pickSuggestion(_ s: AddrSuggest) {
        suppressSuggest = true
        // В поле — только улица и дом (город отдельно, из настроек), без дублирования.
        var line = s.street ?? ""
        if let h = s.house, !h.isEmpty { line += (line.isEmpty ? "" : ", ") + "д. \(h)" }
        manualAddress = line.isEmpty ? (s.value ?? "") : line
        addrLat = s.lat; addrLng = s.lng
        addrSuggestions = []
        selectedAddress = nil
        Task { await quoteDelivery() }
    }
    // Подставить сохранённый адрес (кнопка «Дом»/«Работа»): заполнить все поля и координаты,
    // без повторного показа подсказок.
    private func fillFromSaved(_ a: Address) {
        suppressSuggest = true
        selectedAddress = a.id
        var line = a.street ?? ""
        if let h = a.house, !h.isEmpty { line += (line.isEmpty ? "" : ", ") + "д. \(h)" }
        manualAddress = line
        apartment = a.apartment ?? ""
        entrance = a.entrance ?? ""
        floor = a.floor ?? ""
        intercom = a.intercom ?? ""
        addrLat = a.lat; addrLng = a.lng
        addrSuggestions = []
        Task { await quoteDelivery() }
    }
    private var promoEngineDiscount: Double { promoPreview?.discount ?? 0 }
    private var pointsSpent: Double { promoPreview?.pointsSpent ?? 0 }
    private var freeDeliveryByPromo: Bool { promoPreview?.freeDelivery ?? false }
    private var effectiveDelivery: Double { freeDeliveryByPromo ? 0 : deliveryCost }
    private var payTotal: Double { max(0, cart.total + effectiveDelivery + fee + tip - promoDiscount - promoEngineDiscount - pointsSpent) }

    // Секция адреса/зон вынесена отдельно, чтобы не перегружать тайп-чекер body.
    @ViewBuilder private var deliverySection: some View {
        if delivery == "delivery" {
            Section("Адрес") {
                // Город — из выбранного на главном экране, клиент его не вводит.
                if !cityName.isEmpty {
                    HStack { Text("Город"); Spacer(); Text(cityName).foregroundColor(.secondary) }
                }
                // Сохранённые адреса — кнопки (Дом, Работа…). Нажатие подставляет адрес и координаты.
                if !addresses.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(addresses) { a in
                                Button { fillFromSaved(a) } label: {
                                    Text((a.label?.isEmpty == false ? a.label! : "Адрес"))
                                        .font(.subheadline)
                                        .padding(.horizontal, 14).padding(.vertical, 7)
                                        .background(selectedAddress == a.id ? Brand.accent : Brand.card)
                                        .foregroundColor(selectedAddress == a.id ? .white : Brand.text)
                                        .clipShape(Capsule())
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                TextField("Улица и дом", text: $manualAddress, axis: .vertical)
                    .onChange(of: manualAddress) { v in scheduleSuggest(v) }
                ForEach(addrSuggestions) { s in
                    Button { pickSuggestion(s) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "mappin.circle").foregroundColor(.secondary)
                            Text(s.value ?? "").foregroundColor(Brand.text)
                            Spacer()
                        }
                    }
                }
                TextField("Квартира (по желанию)", text: $apartment).keyboardType(.numbersAndPunctuation)
                TextField("Подъезд (по желанию)", text: $entrance).keyboardType(.numbersAndPunctuation)
                TextField("Этаж (по желанию)", text: $floor).keyboardType(.numbersAndPunctuation)
                TextField("Домофон (по желанию)", text: $intercom).keyboardType(.numbersAndPunctuation)
            }
            // Зону доставки определяет сервер скрыто по адресу — клиент видит только результат.
            if let q = quote {
                Section("Доставка") {
                    if !q.available {
                        Text(q.reason ?? "Доставка по этому адресу недоступна")
                            .font(.caption).foregroundColor(Brand.red)
                    } else {
                        HStack {
                            Text("Стоимость"); Spacer()
                            Text((q.deliveryPrice ?? 0) <= 0 ? "Бесплатно" : Money.rub(q.deliveryPrice)).foregroundColor(.secondary)
                        }
                        if let free = q.freeFrom, free > 0, cart.total < free {
                            FreeDeliveryProgress(free: free, current: cart.total)
                        }
                        if q.belowMin == true {
                            Text("Минимальная сумма заказа для доставки: \(Money.rub(q.minOrder))").font(.caption).foregroundColor(Brand.red)
                        }
                        if let tmin = q.timeMin, let tmax = q.timeMax, tmax > 0 {
                            Text("Время доставки ~\(tmin)–\(tmax) мин").font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
    }

    // Секция «Итого» вынесена отдельно (много опционалов/ветвлений — тяжело для тайп-чекера).
    @ViewBuilder private var totalsSection: some View {
        Section("Итого") {
            HStack { Text("Товары"); Spacer(); Text(Money.rub(cart.total)).foregroundColor(.secondary) }
            if delivery == "delivery", quote?.available == true {
                HStack { Text("Доставка"); Spacer(); Text(deliveryCost == 0 ? "Бесплатно" : Money.rub(deliveryCost)).foregroundColor(.secondary) }
            }
            if fee > 0 { HStack { Text("Сервисный сбор"); Spacer(); Text(Money.rub(fee)).foregroundColor(.secondary) } }
            if tip > 0 { HStack { Text("Чаевые курьеру"); Spacer(); Text(Money.rub(tip)).foregroundColor(.secondary) } }
            if promoDiscount > 0 { HStack { Text("Скидка по промокоду"); Spacer(); Text("−" + Money.rub(promoDiscount)).foregroundColor(.green) } }
            promoPreviewRows
            HStack { Text("К оплате").bold(); Spacer(); Text(Money.rub(payTotal)).bold() }
            if let earned = promoPreview?.pointsEarned, earned > 0 {
                Text("Будет начислено баллов: +\(Int(earned))").foregroundColor(.green).font(.caption)
            }
            // Оплата баллами — простой тумблер. Сервер сам спишет min(баланс, потолок);
            // ручной ввод количества убран (нельзя списать больше доступного).
            if let maxSpend = promoPreview?.pointsSpendMax, maxSpend > 0 {
                Toggle(isOn: $spendAll) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Оплатить баллами")
                        Text(spendAll
                             ? "Спишется \(Int(promoPreview?.pointsSpent ?? maxSpend)) б."
                             : "Доступно \(Int(maxSpend)) б.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .onChange(of: spendAll) { _ in refreshPromo() }
            }
        }
    }

    // Строки применённых акций/подарков/списанных баллов.
    @ViewBuilder private var promoPreviewRows: some View {
        if let pp = promoPreview {
            ForEach(pp.applied ?? []) { a in
                HStack {
                    Text("🎉 " + a.name)
                    Spacer()
                    if (a.discount ?? 0) > 0 { Text("−" + Money.rub(a.discount)).foregroundColor(.green) }
                    else if a.freeDelivery == true { Text("Бесплатная доставка").foregroundColor(.green) }
                    else if (a.points ?? 0) > 0 { Text("+\(Int(a.points ?? 0)) б.").foregroundColor(.green) }
                }
            }
            ForEach(pp.gifts ?? []) { g in
                HStack { Text("🎁 Подарок: " + (g.name ?? "")); Spacer(); Text("×\(Int(g.qty ?? 1))").foregroundColor(.green) }
            }
            if pointsSpent > 0 { HStack { Text("Списано баллов"); Spacer(); Text("−" + Money.rub(pointsSpent)).foregroundColor(.green) } }
        }
    }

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
                            Text("Доставка").tag("delivery"); Text("Самовывоз").tag("pickup"); Text("В зале").tag("dine_in")
                        }.pickerStyle(.segmented)
                    }
                    if delivery == "dine_in" {
                        Section("Стол") {
                            TextField("Номер стола", text: $tableNumber)
                                .keyboardType(.numbersAndPunctuation)
                        }
                    }
                    deliverySection
                    Section("Оплата") {
                        // СБП — первой (Фаза 2.9): конверсия СБП в РФ выше карты.
                        Picker("", selection: $payment) {
                            Text("СБП").tag("sbp"); Text("Онлайн").tag("online_card"); Text("Наличные").tag("cash"); Text("Картой").tag("card_courier")
                        }.pickerStyle(.segmented)
                    }
                    Section("Время") {
                        Toggle("Ко времени", isOn: $scheduledOn)
                        if scheduledOn {
                            DatePicker("Время", selection: $scheduledTime, displayedComponents: .hourAndMinute)
                        }
                    }
                    Section("Комментарий") { TextField("Пожелания к заказу", text: $comment, axis: .vertical) }
                    if delivery == "delivery" {
                        Section("Чаевые курьеру") {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach([0.0, 50.0, 100.0, 150.0], id: \.self) { amount in
                                        Button { tip = amount } label: {
                                            Text(amount == 0 ? "Без чаевых" : Money.rub(amount))
                                                .font(.subheadline).fontWeight(.medium)
                                                .padding(.horizontal, 14).padding(.vertical, 8)
                                                .background(tip == amount ? Brand.accent : Brand.card)
                                                .foregroundColor(tip == amount ? .white : Brand.text)
                                                .clipShape(Capsule())
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    Section("Промокод") {
                        HStack {
                            TextField("Введите промокод", text: $promoInput)
                                .textInputAutocapitalization(.characters).autocorrectionDisabled()
                                .disabled(promoApplied != nil)
                            if promoApplied != nil {
                                Button("Убрать") { promoApplied = nil; promoDiscount = 0; promoInput = ""; promoError = nil }
                                    .foregroundColor(Brand.red)
                            } else {
                                Button(checkingPromo ? "…" : "Применить") { checkPromo() }
                                    .disabled(promoInput.trimmingCharacters(in: .whitespaces).isEmpty || checkingPromo)
                            }
                        }
                        if let pe = promoError { Text(pe).foregroundColor(Brand.red).font(.caption) }
                        if let pa = promoApplied { Text("Промокод \(pa) применён").foregroundColor(.green).font(.caption) }
                    }
                    totalsSection
                    if let e = error { Text(e).foregroundColor(Brand.red).font(.footnote) }
                    Section {
                        Button(action: place) {
                            HStack { Spacer()
                                if placing { ProgressView() } else { Text("Заказать — \(Money.rub(payTotal))").bold() }
                                Spacer() }
                        }.disabled(placing)
                    }
                }
                .navigationTitle("Оформление")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
                .task {
                    Track.beginCheckout(value: payTotal)
                    await loadAddresses()
                    if let slug = cart.shopSlug {
                        shop = try? await API.shared.get("api/v1/shops/\(slug)")
                    }
                    refreshPromo()
                }
                .onChange(of: delivery) { _ in refreshPromo() }
                // Оплата во встроенном браузере (Фаза 2.9).
                .sheet(item: $payLink) { link in SafariView(url: link.url).ignoresSafeArea() }
            }
        }
    }

    private func loadAddresses() async {
        do { addresses = try await API.shared.list("api/v1/profile/addresses")
            // По умолчанию подставляем основной адрес (с координатами) — сразу считается доставка.
            if let def = addresses.first(where: { $0.isDefaultBool }) ?? addresses.first {
                fillFromSaved(def)
            }
        } catch {}
    }

    /// Запросить применение акций/баллов у сервера (единый источник правды).
    private func refreshPromo() {
        guard let shopId = cart.shopId, !cart.lines.isEmpty else { return }
        let items = cart.lines.map { PromoCartItem(productId: $0.productId, qty: $0.qty, modifiers: $0.modifierIds) }
        let req = PromoPreviewRequest(shopId: shopId, items: items, deliveryType: delivery,
                                      deliveryPrice: deliveryCost, promoCode: promoApplied,
                                      spendPoints: 0, spendPointsAll: spendAll)
        Task {
            let pp: PromoPreview? = try? await API.shared.post("api/v1/cart/promo-preview", body: req)
            await MainActor.run { promoPreview = pp }
        }
    }

    private func checkPromo() {
        let code = promoInput.trimmingCharacters(in: .whitespaces).uppercased()
        guard !code.isEmpty else { return }
        checkingPromo = true; promoError = nil
        Task {
            do {
                let r: PromoResult = try await API.shared.post("api/v1/promo/check", body: PromoCheckBody(code: code, subtotal: cart.total, shopId: cart.shopId))
                await MainActor.run {
                    promoDiscount = r.discount ?? 0
                    promoApplied = code
                    checkingPromo = false
                    refreshPromo()
                    if promoDiscount > 0 { Haptics.success() } else { promoError = "Скидка не применима к этому заказу" }
                }
            } catch {
                await MainActor.run {
                    promoError = "Промокод недействителен или не подходит к заказу"
                    promoDiscount = 0; promoApplied = nil; checkingPromo = false
                    Haptics.error()
                }
            }
        }
    }

    // Полный адрес для курьера: город + улица/дом + (по желанию) кв./подъезд/этаж/домофон.
    private var composedAddress: String {
        var parts: [String] = []
        if !cityName.isEmpty { parts.append(cityName) }
        let line = manualAddress.trimmingCharacters(in: .whitespaces)
        if !line.isEmpty { parts.append(line) }
        let apt = apartment.trimmingCharacters(in: .whitespaces); if !apt.isEmpty { parts.append("кв. \(apt)") }
        let ent = entrance.trimmingCharacters(in: .whitespaces); if !ent.isEmpty { parts.append("подъезд \(ent)") }
        let fl = floor.trimmingCharacters(in: .whitespaces); if !fl.isEmpty { parts.append("этаж \(fl)") }
        let dom = intercom.trimmingCharacters(in: .whitespaces); if !dom.isEmpty { parts.append("домофон \(dom)") }
        return parts.joined(separator: ", ")
    }

    private func place() {
        guard let shopId = cart.shopId else { error = "Корзина пуста"; return }
        let table = tableNumber.trimmingCharacters(in: .whitespaces)
        if delivery == "dine_in" && table.isEmpty { error = "Укажите номер стола"; return }
        if delivery == "delivery" {
            if manualAddress.trimmingCharacters(in: .whitespaces).isEmpty { error = "Укажите улицу и дом"; return }
            if addrLat == nil || addrLng == nil { error = "Выберите адрес из подсказок — нужно для расчёта доставки"; return }
        }
        placing = true; error = nil
        let items = cart.lines.map { OrderItemBody(productId: $0.productId, qty: $0.qty, modifiers: $0.modifierIds.isEmpty ? nil : $0.modifierIds) }
        var fullComment = comment
        if scheduledOn {
            let f = DateFormatter(); f.dateFormat = "HH:mm"
            let prefix = "Ко времени: \(f.string(from: scheduledTime))"
            fullComment = comment.isEmpty ? prefix : (prefix + "\n" + comment)
        }
        let body = OrderBody(shopId: shopId, items: items, deliveryType: delivery, paymentType: payment,
                             address: delivery == "delivery" ? composedAddress : nil,
                             comment: fullComment.isEmpty ? nil : fullComment,
                             deliveryPrice: delivery == "delivery" ? deliveryCost : nil,
                             tableNumber: delivery == "dine_in" ? table : nil,
                             tip: (delivery == "delivery" && tip > 0) ? tip : nil,
                             promoCode: promoApplied,
                             spendPoints: nil, spendAll: spendAll ? true : nil,
                             lat: delivery == "delivery" ? addrLat : nil, lng: delivery == "delivery" ? addrLng : nil)
        Task {
            do {
                let r: OrderCreateResult = try await API.shared.post("api/v1/orders", body: body)
                await MainActor.run {
                    Haptics.success()
                    let sName = cart.shopName ?? ""
                    if #available(iOS 16.1, *) {
                        LiveActivityManager.start(orderId: r.id ?? 0, orderNumber: r.dailyNumber ?? r.id ?? 0, shopName: sName, status: "accepted")
                    }
                    Track.purchase(orderId: r.id ?? 0, value: payTotal)
                    cart.clear(); result = r; placing = false; AppReview.recordOrderAndMaybeAsk()
                }
                // Онлайн-оплата (Фаза 2.9): ссылка YooKassa открывается во ВСТРОЕННОМ
                // браузере (SFSafariViewController) — пользователь не теряет приложение.
                // ВАЖНО: только online_card. "sbp" — прямой перевод продавцу по его QR
                // (бизнес-модель: оплата напрямую клиент↔продавец), YooKassa не участвует.
                if payment == "online_card", let oid = r.id,
                   let pay: PayOnlineResp = try? await API.shared.post("api/v1/orders/\(oid)/pay-online"),
                   let link = pay.confirmationUrl, let url = URL(string: link) {
                    await MainActor.run { payLink = PayLink(url: url) }
                }
            } catch { await MainActor.run { Haptics.error(); self.error = error.localizedDescription; placing = false } }
        }
    }
}

// Полоса прогресса до бесплатной доставки. Вынесено отдельно — облегчает тайп-чекер deliverySection.
private struct FreeDeliveryProgress: View {
    let free: Double
    let current: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Добавьте на \(Money.rub(free - current)) до бесплатной доставки")
                .font(.caption).foregroundColor(.secondary)
            ProgressView(value: min(current / free, 1.0))
        }
    }
}
