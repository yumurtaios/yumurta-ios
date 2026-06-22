import SwiftUI

struct LoyaltyView: View {
    @State private var info: LoyaltyInfo?
    @State private var loading = true

    var body: some View {
        ScrollView {
            if loading {
                ProgressView().padding(.top, 60)
            } else if let i = info {
                VStack(spacing: 16) {
                    // Карточка уровня
                    VStack(spacing: 8) {
                        Text(i.level?.icon ?? "🌱").font(.system(size: 52))
                        Text(i.level?.name ?? "—").font(.title).bold().foregroundColor(.white)
                        if let cb = i.level?.cashback, cb > 0 {
                            Text("Кешбэк \(cb)% бонусами с каждого заказа")
                                .font(.subheadline).foregroundColor(.white.opacity(0.95)).multilineTextAlignment(.center)
                        } else {
                            Text("Делайте заказы, чтобы получать кешбэк")
                                .font(.subheadline).foregroundColor(.white.opacity(0.95))
                        }
                    }
                    .frame(maxWidth: .infinity).padding(28)
                    .background(LinearGradient(colors: [Brand.accent, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(RoundedRectangle(cornerRadius: 22))

                    // Прогресс до следующего уровня
                    if let next = i.next {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("До уровня «\(next.name)» \(next.icon) — ещё \(i.toNext ?? 0) \(orderWord(i.toNext ?? 0))")
                                .font(.subheadline)
                            ProgressView(value: progressValue(i)).tint(Brand.accent)
                        }
                        .padding().frame(maxWidth: .infinity, alignment: .leading)
                        .background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        Text("Максимальный уровень достигнут 🎉").font(.subheadline).bold()
                            .frame(maxWidth: .infinity).padding()
                            .background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // Баланс бонусов
                    HStack {
                        Label("Ваши бонусы", systemImage: "gift.fill").foregroundColor(Brand.accent)
                        Spacer()
                        Text("\(Int(i.bonusBalance ?? 0)) ₽").bold()
                    }
                    .padding().background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 16))

                    // Лестница уровней
                    VStack(alignment: .leading, spacing: 0) {
                        Text("УРОВНИ").font(.caption).bold().foregroundColor(.secondary).padding(.bottom, 4)
                        ForEach(i.levels ?? []) { lv in
                            HStack(spacing: 12) {
                                Text(lv.icon).font(.title3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lv.name).fontWeight(lv.key == i.level?.key ? .bold : .regular).foregroundColor(Brand.text)
                                    Text("от \(lv.min ?? 0) заказов").font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                if let cb = lv.cashback, cb > 0 { Text("\(cb)%").foregroundColor(Brand.accent).bold() }
                                if lv.key == i.level?.key { Image(systemName: "checkmark.circle.fill").foregroundColor(Brand.green) }
                            }
                            .padding(.vertical, 10)
                            if lv.id != (i.levels?.last?.id) { Divider() }
                        }
                    }
                    .padding().background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding()
            }
        }
        .navigationTitle("Уровень лояльности").navigationBarTitleDisplayMode(.inline)
        .background(Brand.bg.ignoresSafeArea())
        .task { info = try? await API.shared.get("api/v1/loyalty"); loading = false }
    }

    private func progressValue(_ i: LoyaltyInfo) -> Double {
        guard let cur = i.level?.min, let nextMin = i.next?.min, nextMin > cur else { return 1 }
        let done = Double(i.doneOrders ?? 0)
        return min(1, max(0, (done - Double(cur)) / Double(nextMin - cur)))
    }
    private func orderWord(_ n: Int) -> String {
        let m10 = n % 10, m100 = n % 100
        if m10 == 1 && m100 != 11 { return "заказ" }
        if (2...4).contains(m10) && !(12...14).contains(m100) { return "заказа" }
        return "заказов"
    }
}
