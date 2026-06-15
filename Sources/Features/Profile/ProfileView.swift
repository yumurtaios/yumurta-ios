import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var session: Session
    @State private var profile: Profile?
    @State private var showAuth = false

    var body: some View {
        NavigationStack {
            Group {
                if !session.isLoggedIn {
                    VStack(spacing: 14) {
                        EmptyBox(icon: "👤", title: "Вы не вошли", subtitle: "Войдите, чтобы видеть профиль, бонусы и избранное")
                        Button("Войти") { showAuth = true }.buttonStyle(.borderedProminent).tint(Brand.accent)
                    }
                } else {
                    List {
                        Section {
                            HStack(spacing: 14) {
                                Circle().fill(Brand.accent.opacity(0.2)).frame(width: 54, height: 54)
                                    .overlay(Text(String((profile?.name ?? "U").prefix(1))).font(.title2).bold().foregroundColor(Brand.accent))
                                VStack(alignment: .leading) {
                                    Text(profile?.name ?? "Профиль").font(.headline)
                                    if let p = profile?.phone { Text(p).font(.subheadline).foregroundColor(.secondary) }
                                }
                            }
                        }
                        if let b = profile?.bonusBalance {
                            Section {
                                HStack { Label("Бонусы", systemImage: "gift.fill").foregroundColor(Brand.accent)
                                    Spacer(); Text("\(Int(b))").bold() }
                            }
                        }
                        Section {
                            NavigationLink { FavoritesView() } label: { Label("Избранное", systemImage: "heart.fill") }
                            NavigationLink { BonusesView() } label: { Label("История бонусов", systemImage: "clock.arrow.circlepath") }
                            NavigationLink { AddressesView() } label: { Label("Мои адреса", systemImage: "mappin.and.ellipse") }
                            NavigationLink { NotificationsView() } label: { Label("Уведомления", systemImage: "bell") }
                        }
                        Section {
                            NavigationLink { ReturnsView() } label: { Label("Возвраты", systemImage: "arrow.uturn.left") }
                            NavigationLink { JobsView() } label: { Label("Вакансии", systemImage: "briefcase") }
                            NavigationLink { ApplicationsView() } label: { Label("Мои отклики", systemImage: "paperplane") }
                            NavigationLink { GiftCardView() } label: { Label("Подарочная карта", systemImage: "giftcard") }
                        }
                        Section {
                            NavigationLink { SettingsView() } label: { Label("Настройки", systemImage: "gearshape") }
                        }
                        Section {
                            Button(role: .destructive) { session.signOut(); profile = nil } label: { Label("Выйти", systemImage: "arrow.right.square") }
                        }
                    }
                }
            }
            .navigationTitle("Профиль")
            .navigationDestination(for: Shop.self) { ShopView(shop: $0) }
            .sheet(isPresented: $showAuth) { AuthView() }
            .task { if session.isLoggedIn { await load() } }
            .onChange(of: session.isLoggedIn) { logged in if logged { Task { await load() } } }
        }
    }
    private func load() async { profile = try? await API.shared.get("api/v1/profile") }
}

struct FavoritesView: View {
    @State private var shops: [Shop] = []
    @State private var loading = true
    var body: some View {
        Group {
            if loading { LoadingView() }
            else if shops.isEmpty { EmptyBox(icon: "💔", title: "Нет избранного") }
            else {
                List(shops) { s in NavigationLink(value: s) { Label(s.name ?? "—", systemImage: "storefront") } }
            }
        }
        .navigationTitle("Избранное").navigationBarTitleDisplayMode(.inline)
        .task { do { shops = try await API.shared.list("api/v1/favorites") } catch {}; loading = false }
    }
}

struct BonusesView: View {
    @State private var info: BonusInfo?
    @State private var loading = true
    var body: some View {
        Group {
            if loading { LoadingView() }
            else {
                List {
                    Section { HStack { Text("Баланс").bold(); Spacer(); Text("\(Int(info?.balance ?? 0)) бонусов").foregroundColor(Brand.accent).bold() } }
                    Section("История") {
                        ForEach(info?.history ?? [], id: \.stableId) { row in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(row.reason ?? "—")
                                    Text(DateFmt.short(row.createdAt)).font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text("\((row.amount ?? 0) > 0 ? "+" : "")\(Int(row.amount ?? 0))")
                                    .foregroundColor((row.amount ?? 0) > 0 ? Brand.green : Brand.red).bold()
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Бонусы").navigationBarTitleDisplayMode(.inline)
        .task { info = try? await API.shared.get("api/v1/profile/bonuses"); loading = false }
    }
}
