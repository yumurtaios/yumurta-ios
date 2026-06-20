import ActivityKit
import Foundation

@available(iOS 16.1, *)
enum LiveActivityManager {
    private static func stage(_ s: String) -> Int {
        switch s {
        case "new", "pending", "accepted": return 0
        case "preparing", "cooking", "ready", "cooked": return 1
        case "delivering": return 2
        case "done", "delivered", "completed": return 3
        default: return 0
        }
    }
    private static func content(_ status: String) -> OrderActivityAttributes.ContentState {
        OrderActivityAttributes.ContentState(status: status, statusText: OrderStatus.label(status), stage: stage(status))
    }

    static func start(orderId: Int, orderNumber: Int, shopName: String, status: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if Activity<OrderActivityAttributes>.activities.contains(where: { $0.attributes.orderId == orderId }) { return }
        let attr = OrderActivityAttributes(orderId: orderId, orderNumber: orderNumber, shopName: shopName)
        // .token — чтобы получать push-токен активности и обновлять статус в фоне через APNs
        guard let activity = try? Activity.request(attributes: attr, contentState: content(status), pushType: .token) else { return }
        // Отправляем push-токен активности на сервер (для обновлений при закрытом приложении)
        if #available(iOS 16.2, *) {
            Task {
                for await tokenData in activity.pushTokenUpdates {
                    let token = tokenData.map { String(format: "%02x", $0) }.joined()
                    try? await API.shared.postVoid("api/v1/orders/\(orderId)/live-activity-token", body: ["token": token])
                }
            }
        }
    }

    static func update(orderId: Int, status: String) {
        let done = ["done", "delivered", "completed", "cancelled", "canceled"].contains(status)
        Task {
            for activity in Activity<OrderActivityAttributes>.activities where activity.attributes.orderId == orderId {
                if done {
                    await activity.end(using: content(status), dismissalPolicy: .after(.now.addingTimeInterval(30)))
                } else {
                    await activity.update(using: content(status))
                }
            }
        }
    }

    static func end(orderId: Int) {
        Task {
            for activity in Activity<OrderActivityAttributes>.activities where activity.attributes.orderId == orderId {
                await activity.end(dismissalPolicy: .immediate)
            }
        }
    }
}
