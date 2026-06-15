import SwiftUI

struct GiftCardView: View {
    @State private var code = ""
    @State private var card: GiftCard?
    @State private var loading = false
    @State private var error: String?
    var body: some View {
        Form {
            Section("Код карты") {
                TextField("XXXX-XXXX-XXXX", text: $code).autocorrectionDisabled().textInputAutocapitalization(.characters)
                Button("Проверить") { check() }.disabled(code.count < 4 || loading)
            }
            if loading { ProgressView() }
            if let c = card {
                Section("Баланс") {
                    HStack { Text("На карте"); Spacer(); Text(Money.rub(c.balance)).bold().foregroundColor(Brand.accent) }
                    if let s = c.status { HStack { Text("Статус"); Spacer(); Text(s).foregroundColor(.secondary) } }
                    if let e = c.expiresAt { HStack { Text("Действует до"); Spacer(); Text(DateFmt.short(e)).foregroundColor(.secondary) } }
                }
            }
            if let e = error { Text(e).foregroundColor(Brand.red).font(.footnote) }
        }
        .navigationTitle("Подарочная карта").navigationBarTitleDisplayMode(.inline)
    }
    private func check() {
        loading = true; error = nil; card = nil
        Task {
            do { card = try await API.shared.get("api/v1/gift-cards/\(code.trimmingCharacters(in: .whitespaces))") }
            catch { self.error = "Карта не найдена" }
            loading = false
        }
    }
}
