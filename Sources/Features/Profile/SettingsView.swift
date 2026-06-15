import SwiftUI

struct SettingsView: View {
    @AppStorage("pushEnabled") private var pushEnabled = false
    @AppStorage("biometricLock") private var biometricLock = false
    @AppStorage("appearance") private var appearance = "system"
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
            Section { HStack { Text("Версия"); Spacer(); Text("1.0").foregroundColor(.secondary) } }
        }
        .navigationTitle("Настройки").navigationBarTitleDisplayMode(.inline)
    }
}
