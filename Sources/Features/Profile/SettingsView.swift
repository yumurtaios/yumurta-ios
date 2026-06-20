import SwiftUI

struct SettingsView: View {
    @AppStorage("pushEnabled") private var pushEnabled = false
    @AppStorage("biometricLock") private var biometricLock = false
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("onboarded") private var onboarded = false
    @EnvironmentObject var session: Session
    @State private var showDeleteConfirm = false
    var body: some View {
        Form {
            Section("Оформление") {
                Picker("Тема", selection: $appearance) {
                    Text("Системная").tag("system")
                    Text("Светлая").tag("light")
                    Text("Тёмная").tag("dark")
                }
            }
            Section("Уведомления") {
                Toggle("Push-уведомления", isOn: $pushEnabled)
                    .onChange(of: pushEnabled) { on in if on { Push.shared.requestAuthorization(); Task { await Push.shared.registerIfPossible() } } }
            }
            Section("Безопасность") {
                if Biometric.available {
                    Toggle("Вход по Face ID / Touch ID", isOn: $biometricLock)
                } else {
                    Text("Биометрия недоступна на устройстве").foregroundColor(.secondary)
                }
            }
            Section("О приложении") {
                Link(destination: URL(string: "https://yumurta.ru/privacy")!) {
                    Label("Политика конфиденциальности", systemImage: "lock.shield")
                }
                Link(destination: URL(string: "https://yumurta.ru/terms")!) {
                    Label("Условия использования", systemImage: "doc.text")
                }
                Button { onboarded = false } label: {
                    Label("Показать вводный экран", systemImage: "sparkles")
                }
                HStack { Text("Версия"); Spacer(); Text("1.0").foregroundColor(.secondary) }
            }
            Section {
                Button(role: .destructive) { showDeleteConfirm = true } label: {
                    Label("Удалить аккаунт", systemImage: "trash")
                }
            } footer: {
                Text("Аккаунт и личные данные будут удалены безвозвратно.")
            }
        }
        .navigationTitle("Настройки").navigationBarTitleDisplayMode(.inline)
        .alert("Удалить аккаунт?", isPresented: $showDeleteConfirm) {
            Button("Отмена", role: .cancel) {}
            Button("Удалить", role: .destructive) {
                Task {
                    try? await API.shared.deleteVoid("api/v1/account")
                    await MainActor.run { Haptics.success(); session.signOut() }
                }
            }
        } message: {
            Text("Это действие необратимо. Все ваши данные будут удалены.")
        }
    }
}
