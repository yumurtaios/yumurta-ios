import SwiftUI

@main
struct YumurtaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var session = Session.shared
    @StateObject private var cart = Cart.shared
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .environmentObject(cart)
                .tint(Brand.accent)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var cart: Cart
    @State private var tab = 0
    @State private var locked = UserDefaults.standard.bool(forKey: "biometricLock")
    @AppStorage("appearance") private var appearance = "light"
    @AppStorage("onboarded") private var onboarded = false
    @StateObject private var net = NetworkMonitor.shared
    @StateObject private var router = DeepLinkRouter.shared

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                if !net.online {
                    Text("Нет подключения к интернету")
                        .font(.footnote).fontWeight(.semibold).foregroundColor(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 6)
                        .background(Color.red)
                }
                TabView(selection: $tab) {
                    HomeView().tabItem { Label("Главная", systemImage: "house.fill") }.tag(0)
                    SearchView().tabItem { Label("Поиск", systemImage: "magnifyingglass") }.tag(1)
                    CartView().tabItem { Label("Корзина", systemImage: "cart.fill") }.tag(2)
                        .badge(cart.count == 0 ? 0 : cart.count)
                    OrdersView().tabItem { Label("Заказы", systemImage: "bag.fill") }.tag(3)
                    ProfileView().tabItem { Label("Профиль", systemImage: "person.fill") }.tag(4)
                }
            }
            if locked { LockView(locked: $locked) }
        }
        .animation(.easeInOut, value: net.online)
        .onChange(of: router.requestedTab) { newTab in
            if let t = newTab { tab = t; router.requestedTab = nil }
        }
        .onOpenURL { url in router.handle(url: url) }                       // custom scheme yumurta://
        .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in // Universal Links https://
            if let url = activity.webpageURL { router.handle(url: url) }
        }
        .sheet(isPresented: Binding(
            get: { router.referralCode != nil },
            set: { if !$0 { router.referralCode = nil } }
        )) {
            NavigationStack { ReferralView(prefillCode: router.referralCode) }
        }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { if !$0 { onboarded = true } })) {
            OnboardingView(onFinish: { onboarded = true })
        }
        .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
        .task {
            Push.shared.requestAuthorization()      // запросить разрешение + зарегистрироваться в APNs
            await Push.shared.registerIfPossible()
        }
    }
}

struct LockView: View {
    @Binding var locked: Bool
    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "faceid").font(.system(size: 56)).foregroundColor(Brand.accent)
                Text("Yumurta заблокирован").font(.headline)
                Button("Разблокировать") { unlock() }.buttonStyle(.borderedProminent).tint(Brand.accent)
            }
        }
        .task { unlock() }
    }
    private func unlock() { Task { if await Biometric.authenticate() { locked = false } } }
}
