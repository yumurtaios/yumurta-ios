import Foundation
import FirebaseAnalytics

/// Тонкая обёртка над Firebase Analytics для ключевых событий воронки.
/// Имена событий — стандартные e-commerce, чтобы работали встроенные отчёты Firebase.
enum Track {
    static func viewShop(id: Int, name: String?) {
        Analytics.logEvent(AnalyticsEventViewItemList, parameters: [
            AnalyticsParameterItemListID: "shop_\(id)",
            AnalyticsParameterItemListName: name ?? ""
        ])
    }
    static func viewItem(id: Int, name: String?, price: Double?) {
        Analytics.logEvent(AnalyticsEventViewItem, parameters: [
            AnalyticsParameterItemID: "\(id)",
            AnalyticsParameterItemName: name ?? "",
            AnalyticsParameterPrice: price ?? 0,
            AnalyticsParameterCurrency: "RUB"
        ])
    }
    static func addToCart(id: Int, name: String?, price: Double?, qty: Int) {
        Analytics.logEvent(AnalyticsEventAddToCart, parameters: [
            AnalyticsParameterItemID: "\(id)",
            AnalyticsParameterItemName: name ?? "",
            AnalyticsParameterPrice: price ?? 0,
            AnalyticsParameterQuantity: qty,
            AnalyticsParameterCurrency: "RUB"
        ])
    }
    static func beginCheckout(value: Double) {
        Analytics.logEvent(AnalyticsEventBeginCheckout, parameters: [
            AnalyticsParameterValue: value,
            AnalyticsParameterCurrency: "RUB"
        ])
    }
    static func purchase(orderId: Int, value: Double) {
        Analytics.logEvent(AnalyticsEventPurchase, parameters: [
            AnalyticsParameterTransactionID: "\(orderId)",
            AnalyticsParameterValue: value,
            AnalyticsParameterCurrency: "RUB"
        ])
    }
    static func search(_ term: String) {
        Analytics.logEvent(AnalyticsEventSearch, parameters: [
            AnalyticsParameterSearchTerm: term
        ])
    }
}
