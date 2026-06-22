import Foundation

/// Повтор заказа: тянет актуальные товары и наполняет корзину.
enum Reorder {
    @MainActor
    static func perform(orderId: Int) async -> Bool {
        guard let data: ReorderData = try? await API.shared.get("api/v1/orders/\(orderId)/reorder"),
              let shopId = data.shopId, let items = data.items, !items.isEmpty else { return false }
        let lines: [CartLine] = items.compactMap { it in
            guard let pid = it.productId, let qty = it.qty, qty > 0 else { return nil }
            return CartLine(key: "\(pid)-", productId: pid, name: it.name ?? "",
                            unitPrice: it.price ?? 0, qty: qty, modifierIds: [], modsLabel: "", photo: it.photo)
        }
        guard !lines.isEmpty else { return false }
        Cart.shared.setLines(lines, shopId: shopId, shopName: data.shopName, shopSlug: data.shopSlug)
        Haptics.success()
        return true
    }
}
