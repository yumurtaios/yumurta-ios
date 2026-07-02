import SwiftUI

struct AuthResult: Decodable { let token: String?; let accessToken: String?; let refresh: String?
    var value: String? { token ?? accessToken } }
struct OtpRequestResult: Decodable { let method: String?; let ttl: Int?; let debugCode: String? }

struct AuthView: View {
    @EnvironmentObject var session: Session
    @Environment(\.dismiss) var dismiss
    enum Mode { case code, password }
    @State private var mode: Mode = .code
    @State private var phone = ""
    @State private var password = ""
    @State private var code = ""
    @State private var codeSent = false
    @State private var otpMethod = "call"
    @State private var name = ""
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Способ входа", selection: $mode) {
                        Text("По звонку").tag(Mode.code)
                        Text("По паролю").tag(Mode.password)
                    }.pickerStyle(.segmented)
                }
                Section("Телефон") {
                    TextField("+7 900 000-00-00", text: $phone).keyboardType(.phonePad)
                }
                if mode == .password {
                    Section("Пароль") { SecureField("Пароль", text: $password) }
                } else if codeSent {
                    Section("Код подтверждения") {
                        Text(otpMethod == "flashcall"
                             ? "Вам поступит звонок. Введите последние 4 цифры номера, с которого позвонили."
                             : "Код отправлен в SMS.")
                            .font(.footnote).foregroundColor(.secondary)
                        TextField("0000", text: $code).keyboardType(.numberPad)
                            .font(.title2).multilineTextAlignment(.center)
                    }
                    Section("Имя") {
                        TextField("Ваше имя (если впервые)", text: $name)
                            .textContentType(.name)
                    }
                }
                if let error = error { Text(error).foregroundColor(Brand.red).font(.footnote) }
                Section {
                    Button(action: act) {
                        HStack { Spacer()
                            if loading { ProgressView() } else { Text(actionTitle).bold() }
                            Spacer() }
                    }.disabled(loading)
                }
            }
            .navigationTitle("Вход")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
        }
    }

    private var actionTitle: String {
        if mode == .password { return "Войти" }
        return codeSent ? "Подтвердить код" : "Получить звонок"
    }

    private func act() {
        error = nil; loading = true
        Task {
            do {
                if mode == .password {
                    let r: AuthResult = try await API.shared.post("api/v1/auth/login", body: ["login": phone, "password": password])
                    finish(r.value, refresh: r.refresh)
                } else if !codeSent {
                    let r: OtpRequestResult = try await API.shared.post("api/v1/auth/otp-request", body: ["phone": phone, "channel": "call"])
                    await MainActor.run {
                        otpMethod = r.method ?? "call"
                        if let dc = r.debugCode { code = dc }   // dev-режим: автоподстановка
                        codeSent = true; loading = false
                    }
                } else {
                    let r: AuthResult = try await API.shared.post("api/v1/auth/otp-verify", body: ["phone": phone, "code": code, "name": name])
                    finish(r.value, refresh: r.refresh)
                }
            } catch { await MainActor.run { self.error = error.localizedDescription; loading = false } }
        }
    }
    private func finish(_ token: String?, refresh: String? = nil) {
        Task { @MainActor in
            loading = false
            guard let t = token else { error = "Не получили токен"; return }
            session.signIn(t, refresh: refresh); dismiss()
        }
    }
}
