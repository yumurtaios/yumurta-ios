import SwiftUI
import SafariServices

/// Встроенный браузер (Фаза 2.9): страница оплаты YooKassa открывается ВНУТРИ
/// приложения (SFSafariViewController), а не во внешнем Safari — пользователь
/// не теряет контекст заказа и возвращается свайпом/«Готово».
struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let cfg = SFSafariViewController.Configuration()
        cfg.entersReaderIfAvailable = false
        let vc = SFSafariViewController(url: url, configuration: cfg)
        vc.preferredControlTintColor = UIColor(Brand.accent)
        return vc
    }
    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}

/// Обёртка для .sheet(item:) — URL не Identifiable.
struct PayLink: Identifiable {
    let id = UUID()
    let url: URL
}
