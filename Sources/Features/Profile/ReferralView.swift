import SwiftUI
import UIKit

struct ReferralView: View {
    var prefillCode: String? = nil
    @State private var info: ReferralInfo?
    @State private var loading = true
    @State private var friendCode = ""
    @State private var applyMsg: String?
    @State private var applyOk = false
    @State private var applying = false

    private var reward: Int { info?.reward ?? 200 }
    private var shareText: String {
        "Заказывай в Yumurta! Введи мой код \(info?.code ?? "") до первого заказа — получим по \(reward) бонусов каждый: https://yumurta.ru/r/\(info?.code ?? "")"
    }

    var body: some View {
        ScrollView {
            if loading {
                ProgressView().padding(.top, 60)
            } else {
                VStack(spacing: 16) {
                    // Карточка с кодом
                    VStack(spacing: 12) {
                        Image(systemName: "gift.fill").font(.system(size: 40)).foregroundColor(.white)
                        Text("Ваш код").font(.subheadline).foregroundColor(.white.opacity(0.9))
                        Text(info?.code ?? "—")
                            .font(.system(size: 34, weight: .heavy, design: .monospaced))
                            .foregroundColor(.white).tracking(4)
                        Text("Пригласите друга — получите по \(reward) бонусов каждый")
                            .font(.footnote).foregroundColor(.white.opacity(0.95)).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(28)
                    .background(LinearGradient(colors: [Brand.accent, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(RoundedRectangle(cornerRadius: 22))

                    // Поделиться + копировать
                    if let code = info?.code, !code.isEmpty {
                        HStack(spacing: 12) {
                            ShareLink(item: shareText) {
                                Label("Поделиться", systemImage: "square.and.arrow.up").bold()
                                    .frame(maxWidth: .infinity).padding()
                                    .background(Brand.accent).foregroundColor(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            Button {
                                UIPasteboard.general.string = code
                            } label: {
                                Label("Копировать", systemImage: "doc.on.doc").bold()
                                    .frame(maxWidth: .infinity).padding()
                                    .background(Brand.card).foregroundColor(Brand.text)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }

                    // Приглашено
                    HStack {
                        Label("Приглашено друзей", systemImage: "person.2.fill").foregroundColor(Brand.accent)
                        Spacer()
                        Text("\(info?.invited ?? 0)").bold()
                    }
                    .padding().background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))

                    // Ввести код друга
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Есть код друга?").font(.subheadline).bold().foregroundColor(Brand.text)
                        HStack {
                            TextField("Код", text: $friendCode)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .padding(12).background(Brand.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                            Button { Task { await apply() } } label: {
                                if applying { ProgressView() } else { Text("ОК").bold() }
                            }
                            .disabled(friendCode.isEmpty || applying)
                            .padding(.horizontal, 18).padding(.vertical, 12)
                            .background(Brand.accent).foregroundColor(.white).clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        if let m = applyMsg {
                            Text(m).font(.footnote).foregroundColor(applyOk ? Brand.green : Brand.red)
                        }
                        Text("Код можно ввести только до первого заказа.").font(.caption).foregroundColor(.secondary)
                    }
                    .padding().background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))

                    // Как это работает
                    VStack(alignment: .leading, spacing: 14) {
                        Text("КАК ЭТО РАБОТАЕТ").font(.caption).bold().foregroundColor(.secondary)
                        howRow("1", "Поделитесь кодом", "Отправьте код другу любым способом")
                        howRow("2", "Друг вводит код", "До своего первого заказа в приложении")
                        howRow("3", "Бонусы обоим", "После первого заказа друга вы оба получаете по \(reward) бонусов")
                    }
                    .padding().background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding()
            }
        }
        .navigationTitle("Пригласить друга").navigationBarTitleDisplayMode(.inline)
        .background(Brand.bg.ignoresSafeArea())
        .task {
            await load()
            if let c = prefillCode, !c.isEmpty, friendCode.isEmpty {
                friendCode = c.uppercased()
                await apply()
            }
        }
    }

    private func howRow(_ n: String, _ title: String, _ sub: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(n).font(.headline).foregroundColor(.white)
                .frame(width: 28, height: 28).background(Brand.accent).clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold().foregroundColor(Brand.text)
                Text(sub).font(.caption).foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private func load() async {
        info = try? await API.shared.get("api/v1/referral"); loading = false
    }
    private func apply() async {
        applying = true; applyMsg = nil
        do {
            let _: ApplyResult = try await API.shared.post("api/v1/referral/apply", body: ["code": friendCode.uppercased()])
            applyOk = true; applyMsg = "Код принят! Бонусы придут после вашего первого заказа."
            friendCode = ""
            await load()
        } catch {
            applyOk = false
            if case let APIError.server(msg) = error { applyMsg = msg } else { applyMsg = "Не удалось применить код" }
        }
        applying = false
    }
}

private struct ApplyResult: Decodable { let applied: Bool? }
