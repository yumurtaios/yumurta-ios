import SwiftUI

struct ProfileUpdateBody: Encodable { let name: String; let email: String? }

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var loading = true
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        Form {
            Section("Имя") {
                TextField("Ваше имя", text: $name).textContentType(.name)
            }
            Section("Email") {
                TextField("email@example.com", text: $email)
                    .keyboardType(.emailAddress).textContentType(.emailAddress)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
            }
            Section("Телефон") {
                Text(phone.isEmpty ? "—" : phone).foregroundColor(.secondary)
                Text("Телефон — это логин, изменить его здесь нельзя").font(.caption).foregroundColor(.secondary)
            }
            if let error { Text(error).foregroundColor(Brand.red).font(.footnote) }
            Section {
                Button { save() } label: {
                    if saving { ProgressView().frame(maxWidth: .infinity) }
                    else { Text("Сохранить").bold().frame(maxWidth: .infinity) }
                }
                .disabled(saving || name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Редактировать профиль").navigationBarTitleDisplayMode(.inline)
        .overlay { if loading { LoadingView() } }
        .task { await load() }
    }

    private func load() async {
        if let p: Profile = try? await API.shared.get("api/v1/profile") {
            name = p.name ?? ""; email = p.email ?? ""; phone = p.phone ?? ""
        }
        loading = false
    }

    private func save() {
        saving = true; error = nil
        Task {
            do {
                try await API.shared.putVoid("api/v1/profile",
                    body: ProfileUpdateBody(name: name.trimmingCharacters(in: .whitespaces),
                                            email: email.isEmpty ? nil : email))
                await MainActor.run { Haptics.success(); saving = false; dismiss() }
            } catch {
                await MainActor.run { Haptics.error(); self.error = error.localizedDescription; saving = false }
            }
        }
    }
}
