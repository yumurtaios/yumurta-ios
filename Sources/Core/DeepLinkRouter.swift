import Combine

/// Связывает Siri/Shortcuts-команды с навигацией приложения.
final class DeepLinkRouter: ObservableObject {
    static let shared = DeepLinkRouter()
    @Published var requestedTab: Int?   // 0 главная, 2 корзина, 3 заказы
    private init() {}
}
