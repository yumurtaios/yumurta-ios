import AppIntents

/// «Повторить последний заказ» — открывает приложение на вкладке Заказы.
@available(iOS 16.0, *)
struct RepeatLastOrderIntent: AppIntent {
    static var title: LocalizedStringResource = "Повторить последний заказ"
    static var openAppWhenRun: Bool = true
    @MainActor
    func perform() async throws -> some IntentResult {
        DeepLinkRouter.shared.requestedTab = 3
        return .result()
    }
}

/// «Открыть Yumurta» — просто открыть приложение.
@available(iOS 16.0, *)
struct OpenYumurtaIntent: AppIntent {
    static var title: LocalizedStringResource = "Открыть Yumurta"
    static var openAppWhenRun: Bool = true
    @MainActor
    func perform() async throws -> some IntentResult { .result() }
}

@available(iOS 16.0, *)
struct YumurtaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RepeatLastOrderIntent(),
            phrases: [
                "Повторить заказ в \(.applicationName)",
                "Закажи моё обычное в \(.applicationName)",
                "Мой обычный заказ в \(.applicationName)"
            ],
            shortTitle: "Повторить заказ",
            systemImageName: "arrow.clockwise"
        )
        AppShortcut(
            intent: OpenYumurtaIntent(),
            phrases: ["Открой \(.applicationName)"],
            shortTitle: "Открыть",
            systemImageName: "bag.fill"
        )
    }
}
