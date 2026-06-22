import Foundation
import Combine

struct CartLine: Codable, Identifiable {
    let key: String
    let productId: Int
    let name: String
    let unitPrice: Double
    var qty: Int
    let modifierIds: [Int]
    let modsLabel: String
    let photo: String?
    var id: String { key }
}


final class Cart: ObservableObject {
    static let shared = Cart()
    @Published private(set) var lines: [CartLine] = []
    @Published private(set) var shopId: Int?
    @Published private(set) var shopName: String?
    @Published private(set) var shopSlug: String?

    var count: Int { lines.reduce(0) { $0 + $1.qty } }
    var total: Double { lines.reduce(0) { $0 + $1.unitPrice * Double($1.qty) } }
    var isEmpty: Bool { lines.isEmpty }

    private init() { load() }

    /// Заменить корзину набором позиций (для «Заказать снова»).
    func setLines(_ newLines: [CartLine], shopId: Int, shopName: String?, shopSlug: String?) {
        lines = newLines
        self.shopId = shopId; self.shopName = shopName; self.shopSlug = shopSlug
        save()
    }

    func add(product: ProductDetail, modifierIds: [Int], options: [ModifierOption], shopId: Int, shopName: String?) {
        if self.shopId != nil && self.shopId != shopId { lines = [] } // корзина из одного заведения
        self.shopId = shopId; self.shopName = shopName; self.shopSlug = product.shopSlug
        let chosen = options.filter { modifierIds.contains($0.id) }
        let modPrice = chosen.reduce(0) { $0 + ($1.price ?? 0) }
        let key = "\(product.id)-\(modifierIds.sorted().map(String.init).joined(separator: ","))"
        if let idx = lines.firstIndex(where: { $0.key == key }) { lines[idx].qty += 1 }
        else {
            lines.append(CartLine(key: key, productId: product.id, name: product.name ?? "",
                unitPrice: (product.price ?? 0) + modPrice, qty: 1, modifierIds: modifierIds,
                modsLabel: chosen.compactMap { $0.name }.joined(separator: ", "),
                photo: product.photos?.first?.pathWebp))
        }
        Track.addToCart(id: product.id, name: product.name, price: product.price, qty: 1)
        save()
    }
    func inc(_ key: String) { if let i = lines.firstIndex(where: { $0.key == key }) { lines[i].qty += 1; save() } }
    func dec(_ key: String) {
        if let i = lines.firstIndex(where: { $0.key == key }) {
            if lines[i].qty <= 1 { lines.remove(at: i) } else { lines[i].qty -= 1 }
            if lines.isEmpty { shopId = nil; shopName = nil; shopSlug = nil }
            save()
        }
    }
    func clear() { lines = []; shopId = nil; shopName = nil; shopSlug = nil; save() }

    private func save() {
        if let d = try? JSONEncoder().encode(lines) { UserDefaults.standard.set(d, forKey: "cart_lines") }
        UserDefaults.standard.set(shopId ?? 0, forKey: "cart_shop")
        UserDefaults.standard.set(shopName, forKey: "cart_shop_name")
        UserDefaults.standard.set(shopSlug, forKey: "cart_shop_slug")
    }
    private func load() {
        if let d = UserDefaults.standard.data(forKey: "cart_lines"), let l = try? JSONDecoder().decode([CartLine].self, from: d) { lines = l }
        let s = UserDefaults.standard.integer(forKey: "cart_shop"); shopId = s == 0 ? nil : s
        shopName = UserDefaults.standard.string(forKey: "cart_shop_name")
        shopSlug = UserDefaults.standard.string(forKey: "cart_shop_slug")
    }
}

/// Расчёт сервисного сбора (как на сервере): берётся с клиента только при payer == "client".
enum Fees {
    static func service(subtotal: Double, shop: ShopDetail?) -> Double {
        guard let shop, (shop.serviceFeePayer ?? "") == "client" else { return 0 }
        if (shop.serviceFeeType ?? "percent") == "fixed" { return shop.serviceFeeFixed ?? 0 }
        let v = subtotal * (shop.serviceFeePercent ?? 0) / 100
        return (v * 100).rounded() / 100
    }
}
