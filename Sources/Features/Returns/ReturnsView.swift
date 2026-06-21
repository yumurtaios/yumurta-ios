import SwiftUI

struct ReturnsView: View {
    @State private var items: [ReturnItem] = []
    @State private var loading = true
    var body: some View {
        Group {
            if loading { ListRowsSkeleton() }
            else if items.isEmpty { EmptyBox(icon: "↩️", title: "Возвратов нет", subtitle: "Оформить возврат можно из карточки заказа") }
            else {
                List(items) { r in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text("Заказ № \(r.orderId ?? 0)").bold(); Spacer(); StatusBadge(status: r.status) }
                        if let shop = r.shop { Text(shop).font(.subheadline).foregroundColor(.secondary) }
                        HStack {
                            Text(DateFmt.short(r.createdAt)).font(.caption).foregroundColor(.secondary)
                            Spacer()
                            if let amt = r.refundAmount { Text("к возврату \(Money.rub(amt))").font(.caption).bold() }
                        }
                    }.padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Возвраты").navigationBarTitleDisplayMode(.inline)
        .task { do { items = try await API.shared.list("api/v1/returns") } catch {}; loading = false }
    }
}

struct ReturnCreateView: View {
    let orderId: Int
    @Environment(\.dismiss) var dismiss
    @State private var type = "full"
    @State private var reason = "quality"
    @State private var text = ""
    @State private var sending = false
    @State private var done = false
    @State private var error: String?

    private let reasons: [(String, String)] = [
        ("quality", "Плохое качество"), ("wrong", "Привезли не то"),
        ("late", "Долгое ожидание"), ("other", "Другое")
    ]
    var body: some View {
        NavigationStack {
            if done {
                VStack(spacing: 14) { Text("✅").font(.system(size: 56)); Text("Заявка на возврат отправлена").font(.headline)
                    Button("Готово") { dismiss() }.buttonStyle(.borderedProminent).tint(Brand.accent) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Form {
                    Section("Тип") {
                        Picker("", selection: $type) { Text("Полный").tag("full"); Text("Частичный").tag("partial") }.pickerStyle(.segmented)
                    }
                    Section("Причина") {
                        Picker("Причина", selection: $reason) { ForEach(reasons, id: \.0) { Text($0.1).tag($0.0) } }
                    }
                    Section("Комментарий") { TextField("Опишите проблему", text: $text, axis: .vertical) }
                    if let e = error { Text(e).foregroundColor(Brand.red).font(.footnote) }
                    Section { Button(action: send) { HStack { Spacer(); if sending { ProgressView() } else { Text("Отправить").bold() }; Spacer() } }.disabled(sending) }
                }
                .navigationTitle("Возврат заказа № \(orderId)").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
            }
        }
    }
    private func send() {
        sending = true; error = nil
        Task {
            do {
                try await API.shared.postVoid("api/v1/returns", body: ReturnCreateBody(orderId: orderId, type: type, reasonCode: reason, reasonText: text.isEmpty ? nil : text))
                await MainActor.run { done = true; sending = false }
            } catch { await MainActor.run { self.error = error.localizedDescription; sending = false } }
        }
    }
}
