import ActivityKit
import Foundation

@available(iOS 16.1, *)
struct OrderActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var status: String        // сырой статус
        var statusText: String    // подпись для показа
        var stage: Int            // 0..3 для прогресса
    }
    var orderId: Int              // стабильный ключ для поиска активности
    var orderNumber: Int          // дневной номер для показа
    var shopName: String
}
