import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var session: Session
    @State private var profile: Profile?
    @State private var showAuth = false

    var body: some View {
        NavigationStack {
            Group {
                if !session.isLoggedIn {
                    VStack(spacing: 16) {
                        Text("👤").font(.system(size: 48))
                        Text("Вы не вошли").font(.headline)
                        Text("Войдите, чтобы видеть профиль, бонусы и избранное").font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
                        Button("Войти") { showAuth = true }.buttonStyle(.borderedProminent).tint(Brand.accent)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity).padding()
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
                            NavigationLink { PlusView() } label: { Label("Yumurta Plus ✨", systemImage: "sparkles") }
                            NavigationLink { LoyaltyView() } label: { Label("Уровень лояльности", systemImage: "crown.fill") }
                            NavigationLink { ReferralView() } label: { Label("Пригласить друга", systemImage: "gift.fill") }
                            NavigationLink { EditProfileView() } label: { Label("Редактировать профиль", systemImage: "person.text.rectangle") }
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
                            Button(role: .destructive) { Task { try? await API.shared.postVoid("api/v1/auth/logout") }; session.signOut(); profile = nil } label: { Label("Выйти", systemImage: "arrow.right.square") }
                        }
                    }
                }
            }
            .navigationTitle("Профиль")
            .navigationDestination(for: Shop.self) { ShopView(shop: $0) }
            .refreshable { if session.isLoggedIn { await load() } }
            .sheet(isPresented: $showAuth) { AuthView() }
            .task { if session.isLoggedIn { await load() } }
            .onChange(of: session.isLoggedIn) { logged in if logged { Task { await load() } } }
        }
    }
    private func load() async { profile = try? await API.shared.get("api/v1/profile") }
}

struct FavoritesView: View {
    @State private var tab = 0
    @State private var products: [Product] = []
    @State private var shops: [Shop] = []
    @State private var loading = true
    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                Text("Товары").tag(0)
                Text("Заведения").tag(1)
            }.pickerStyle(.segmented).padding()
            Group {
                if loading { ProfileSkeleton() }
                else if tab == 0 {
                    if products.isEmpty { EmptyBox(icon: "💔", title: "Нет избранных товаров") }
                    else {
                        List {
                            ForEach(products) { p in
                                NavigationLink { ProductView(route: ProductRoute(id: p.id, shopId: p.shopId, shopName: nil)) } label: {
                                    HStack(spacing: 12) {
                                        RemoteImage(path: p.photo).frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 8))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(p.name ?? "—").foregroundColor(Brand.text)
                                            Text(Money.rub(p.price)).font(.caption).foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }.onDelete { idx in Task { await removeProducts(idx) } }
                        }
                    }
                } else {
                    if shops.isEmpty { EmptyBox(icon: "💔", title: "Нет избранных заведений") }
                    else {
                        List {
                            ForEach(shops) { s in NavigationLink { ShopView(shop: s) } label: { Label(s.name ?? "—", systemImage: "storefront") } }
                                .onDelete { idx in Task { await removeShops(idx) } }
                        }
                    }
                }
            }
        }
        .navigationTitle("Избранное").navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        products = (try? await API.shared.list("api/v1/product-favorites")) ?? []
        shops = (try? await API.shared.list("api/v1/favorites")) ?? []
        loading = false
    }
    private func removeProducts(_ idx: IndexSet) async {
        for i in idx { try? await API.shared.deleteVoid("api/v1/product-favorites/\(products[i].id)") }
        products.remove(atOffsets: idx)
    }
    private func removeShops(_ idx: IndexSet) async {
        for i in idx { try? await API.shared.deleteVoid("api/v1/favorites/\(shops[i].id)") }
        shops.remove(atOffsets: idx)
    }
}

struct BonusesView: View {
    @State private var balance: Double = 0
    @State private var history: [BonusTx] = []
    @State private var loading = true
    var body: some View {
        Group {
            if loading { LoadingView() }
            else {
                List {
                    Section { HStack { Text("Баланс").bold(); Spacer(); Text("\(Int(balance)) бонусов").foregroundColor(Brand.accent).bold() } }
                    if !history.isEmpty {
                        Section("История") {
                            ForEach(history, id: \.stableId) { t in
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(bonusLabel(t.type) + (t.shop.map { " · \($0)" } ?? ""))
                                        Text(DateFmt.short(t.createdAt)).font(.caption).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text("\(t.type == "earn" ? "+" : "−")\(Int(t.amount ?? 0))")
                                        .foregroundColor(t.type == "earn" ? Brand.green : Brand.red).bold()
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Бонусы").navigationBarTitleDisplayMode(.inline)
        .task {
            let bals: [BonusShopBalance] = (try? await API.shared.list("api/v1/profile/bonuses")) ?? []
            balance = bals.reduce(0) { $0 + ($1.balance ?? 0) }
            history = (try? await API.shared.list("api/v1/profile/bonuses/history")) ?? []
            loading = false
        }
    }
    private func bonusLabel(_ t: String?) -> String {
        switch t { case "earn": return "Начислено"; case "spend": return "Списано"; case "expire": return "Сгорело"; default: return t ?? "" }
    }
}
