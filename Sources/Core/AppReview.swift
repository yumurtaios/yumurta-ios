import StoreKit
import UIKit

/// Просьба оценить приложение в App Store — после нескольких успешных заказов.
enum AppReview {
    static func recordOrderAndMaybeAsk() {
        let key = "orders_count_for_review"
        let n = UserDefaults.standard.integer(forKey: key) + 1
        UserDefaults.standard.set(n, forKey: key)
        guard n == 2 || n == 5 || (n > 5 && n % 10 == 0) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if let scene = UIApplication.shared.connectedScenes
                .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
                SKStoreReviewController.requestReview(in: scene)
            }
        }
    }
}
