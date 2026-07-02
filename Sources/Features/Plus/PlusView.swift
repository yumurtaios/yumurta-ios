import SwiftUI

/// Yumurta Plus (Фаза 3.2): статус подписки, бенефиты, оформление.
/// Оплата — разовый платёж YooKassa во встроенном браузере (SafariView);
/// после закрытия шторки активируем подписку по payment_id.
struct PlusInfoModel: Decodable {
    let active: Bool?
    let until: String?
    @LenientDecimal var priceMonth: Decimal?
    @LenientDouble var cashbackBonus: Double?
    let benefits: [String]?
}
struct PlusPayResp: Decodable { let confirmationUrl: String?; let paymentId: String? }
struct PlusActivateResp: Decodable { let active: Bool?; let until: String? }

struct PlusView: View {
    @State private var info: PlusInfoModel?
    @State private var loading = true
    @State private var busy = false
    @State private var message: String?
    @State private var payLink: PayLink?
    @State private var pendingPaymentId: String?

    var body: some View {
        Group {
            if loading { LoadingView() }
            else if let i = info {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text((i.active ?? false) ? "✨ Plus активна" : "✨ Yumurta Plus")
                                .font(.title2).bold().foregroundColor(.white)
                            Text((i.active ?? false)
                                 ? "Действует до \(String(i.until?.prefix(10) ?? "—"))"
                                 : "Подписка для тех, кто заказывает часто")
                                .font(.subheadline).foregroundColor(.white.opacity(0.9))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)
                        .listRowBackground(
                            LinearGradient(colors: [Color(red: 1, green: 0.48, blue: 0), Color(red: 1, green: 0.23, blue: 0)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                    }
                    Section("Что даёт Plus") {
                        ForEach(i.benefits ?? [], id: \.self) { b in
                            Label(b, systemImage: "checkmark.circle.fill").foregroundColor(Brand.text)
                        }
                    }
                    if let m = message { Section { Text(m).foregroundColor(Brand.accent).bold() } }
                    Section {
                        Button(action: subscribe) {
                            HStack {
                                Spacer()
                                if busy { ProgressView() }
                                else {
                                    let price = i.priceMonth.map { NSDecimalNumber(decimal: $0).doubleValue }
                                    Text(((i.active ?? false) ? "Продлить за " : "Оформить за ") + Money.rub(price) + "/мес").bold()
                                }
                                Spacer()
                            }
                        }.disabled(busy)
                    }
                }
            } else { EmptyBox(icon: "✨", title: "Недоступно", subtitle: "Попробуйте позже") }
        }
        .navigationTitle("Yumurta Plus").navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        // Закрыли страницу оплаты → пробуем активировать подписку.
        .sheet(item: $payLink, onDismiss: { Task { await tryActivate() } }) { link in
            SafariView(url: link.url).ignoresSafeArea()
        }
    }

    private func load() async {
        loading = true
        info = try? await API.shared.get("api/v1/plus")
        loading = false
    }
    private func subscribe() {
        busy = true; message = nil
        Task {
            defer { busy = false }
            if let r: PlusPayResp = try? await API.shared.post("api/v1/plus/subscribe"),
               let link = r.confirmationUrl, let url = URL(string: link) {
                pendingPaymentId = r.paymentId
                await MainActor.run { payLink = PayLink(url: url) }
            } else {
                await MainActor.run { message = "Не удалось создать платёж — попробуйте позже" }
            }
        }
    }
    private func tryActivate() async {
        guard let pid = pendingPaymentId else { return }
        if let r: PlusActivateResp = try? await API.shared.post("api/v1/plus/activate", body: ["payment_id": pid]),
           r.active == true {
            pendingPaymentId = nil
            await MainActor.run { message = "Yumurta Plus активна! ✨"; Haptics.success() }
            await load()
        } else {
            await MainActor.run { message = "Оплата ещё не подтверждена — проверим при следующем открытии" }
        }
    }
}
