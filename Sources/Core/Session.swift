import Foundation
import Combine


final class Session: ObservableObject {
    static let shared = Session()
    @Published private(set) var token: String?
    @Published var cityId: Int? { didSet { UserDefaults.standard.set(cityId ?? 0, forKey: "cityId") } }
    @Published var cityName: String? { didSet { UserDefaults.standard.set(cityName, forKey: "cityName") } }

    var isLoggedIn: Bool { token != nil }

    private init() {
        token = UserDefaults.standard.string(forKey: "token")
        let c = UserDefaults.standard.integer(forKey: "cityId"); cityId = c == 0 ? nil : c
        cityName = UserDefaults.standard.string(forKey: "cityName")
        // При 401 (истёкший токен) аккуратно выходим из аккаунта.
        API.shared.onUnauthorized = { [weak self] in self?.signOut() }
    }
    func signIn(_ token: String) { self.token = token; UserDefaults.standard.set(token, forKey: "token") }
    func signOut() { token = nil; UserDefaults.standard.removeObject(forKey: "token") }
}
