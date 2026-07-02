import SwiftUI
import PhotosUI

struct OrderDetailView: View {
    let orderId: Int
    @State private var order: OrderDetail?
    @State private var loading = true
    @State private var showTrack = false
    @State private var showNps = false
    @State private var showReview = false
    @State private var showReturn = false
    @State private var showComplaint = false

    var body: some View {
        Group {
            if loading { LoadingView() }
            else if let o = order {
                List {
                    Section {
                        HStack { Text("Статус"); Spacer(); StatusBadge(status: o.status) }
                        if let n = o.shopName { HStack { Text("Заведение"); Spacer(); Text(n).foregroundColor(.secondary) } }
                        if let a = o.address, !a.isEmpty { HStack { Text("Адрес"); Spacer(); Text(a).foregroundColor(.secondary).multilineTextAlignment(.trailing) } }
                        HStack { Text("Дата"); Spacer(); Text(DateFmt.short(o.createdAt)).foregroundColor(.secondary) }
                    }
                    Section("Состав") {
                        ForEach(o.items ?? []) { it in
                            if let pid = it.productId, pid > 0 {
                                NavigationLink {
                                    ProductView(route: ProductRoute(id: pid, shopId: nil, shopName: o.shopName))
                                } label: {
                                    HStack { Text("\(fmtQty(it.qty ?? 1, it.unit))×").foregroundColor(Brand.accent).bold()
                                        Text(it.name ?? "—").foregroundColor(Brand.text); Spacer(); Text(Money.rub(it.price)).foregroundColor(.secondary) }
                                }
                            } else {
                                HStack { Text("\(fmtQty(it.qty ?? 1, it.unit))×").foregroundColor(Brand.accent).bold()
                                    Text(it.name ?? "—"); Spacer(); Text(Money.rub(it.price)).foregroundColor(.secondary) }
                            }
                        }
                        if let s = o.subtotal { HStack { Text("Товары"); Spacer(); Text(Money.rub(s)).foregroundColor(.secondary) } }
                        if let d = o.deliveryPrice, d > 0 { HStack { Text("Доставка"); Spacer(); Text(Money.rub(d)).foregroundColor(.secondary) } }
                        if let f = o.serviceFee, f > 0 { HStack { Text("Сервисный сбор"); Spacer(); Text(Money.rub(f)).foregroundColor(.secondary) } }
                        if let t = o.tip, t > 0 { HStack { Text("Чаевые курьеру"); Spacer(); Text(Money.rub(t)).foregroundColor(.secondary) } }
                        if let d = o.discount, d > 0 { HStack { Text(o.promoCode.map { "Скидка (\($0))" } ?? "Скидка по промокоду"); Spacer(); Text("−" + Money.rub(d)).foregroundColor(.green) } }
                        if let ps = o.pointsSpent, ps > 0 { HStack { Text("Оплачено баллами"); Spacer(); Text("−" + Money.rub(ps)).foregroundColor(.green) } }
                        HStack { Text("Итого").bold(); Spacer(); Text(Money.rub(o.total)).bold() }
                        if let pe = o.pointsEarned, pe > 0 { HStack { Text("Начислено баллов"); Spacer(); Text("+\(Int(pe))").foregroundColor(.green) }.font(.caption) }
                    }
                    Section {
                        Button { showTrack = true } label: { Label("Отследить заказ", systemImage: "map") }
                        Button { repeatOrder() } label: { Label("Повторить заказ", systemImage: "arrow.clockwise") }
                        if isDone(o.status) {
                            Button { showNps = true } label: { Label("Оценить сервис", systemImage: "hand.thumbsup") }
                            Button { showReview = true } label: { Label("Оставить отзыв", systemImage: "star") }
                        }
                        Button { showReturn = true } label: { Label("Оформить возврат", systemImage: "arrow.uturn.left") }
                        // «Пожаловаться» (ComplaintBody в API уже был — теперь есть UI).
                        Button { showComplaint = true } label: { Label("Пожаловаться", systemImage: "exclamationmark.bubble") }
                        if canCancel(o.status) {
                            Button(role: .destructive) { cancel() } label: { Label("Отменить", systemImage: "xmark.circle") }
                        }
                    }
                }
            } else { EmptyBox(icon: "🧾", title: "Заказ не найден") }
        }
        .navigationTitle("Заказ").navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showTrack) { TrackView(orderId: orderId) }
        .sheet(isPresented: $showNps) { NpsSheet(orderId: orderId) }
        .sheet(isPresented: $showReview) { ReviewSheet(orderId: orderId) }
        .sheet(isPresented: $showReturn) { ReturnCreateView(orderId: orderId) }
        .sheet(isPresented: $showComplaint) { ComplaintSheet(orderId: orderId, shopName: order?.shopName) }
        .task { await load() }
    }
    private func isDone(_ s: String?) -> Bool { ["done", "delivered", "completed"].contains(s ?? "") }
    private func canCancel(_ s: String?) -> Bool { ["new", "pending", "accepted"].contains(s ?? "") }
    private func load() async {
        loading = true
        do { order = try await API.shared.get("api/v1/orders/\(orderId)") } catch {}
        loading = false
        if #available(iOS 16.1, *), let st = order?.status { LiveActivityManager.update(orderId: orderId, status: st) }
    }
    private func cancel() { Task { try? await API.shared.postVoid("api/v1/orders/\(orderId)/cancel"); await load() } }
    private func repeatOrder() {
        Task {
            if await Reorder.perform(orderId: orderId) {
                DeepLinkRouter.shared.requestedTab = 2   // открыть корзину
            }
        }
    }
}

struct NpsSheet: View {
    let orderId: Int
    @Environment(\.dismiss) var dismiss
    @State private var score = 8
    @State private var comment = ""
    @State private var sending = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Оцените от 0 до 10") {
                    Stepper("Оценка: \(score)", value: $score, in: 0...10)
                    HStack { ForEach(0...10, id: \.self) { i in
                        Circle().fill(i <= score ? Brand.accent : Color(.tertiarySystemFill)).frame(width: 16, height: 16)
                            .onTapGesture { score = i } } }
                }
                Section("Комментарий") { TextField("По желанию", text: $comment, axis: .vertical) }
                Button(action: send) { HStack { Spacer(); if sending { ProgressView() } else { Text("Отправить").bold() }; Spacer() } }.disabled(sending)
            }
            .navigationTitle("Оценка сервиса").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
        }
    }
    private func send() {
        sending = true
        Task { try? await API.shared.postVoid("api/v1/orders/\(orderId)/nps", body: NpsBody(score: score, comment: comment.isEmpty ? nil : comment)); await MainActor.run { dismiss() } }
    }
}

struct ReviewSheet: View {
    let orderId: Int
    @Environment(\.dismiss) var dismiss
    @State private var rating = 5
    @State private var text = ""
    @State private var sending = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []
    var body: some View {
        NavigationStack {
            Form {
                Section("Оценка") {
                    HStack { ForEach(1...5, id: \.self) { i in
                        Image(systemName: i <= rating ? "star.fill" : "star").foregroundColor(.orange).font(.title2)
                            .onTapGesture { rating = i } } }
                }
                Section("Отзыв") { TextField("Расскажите о заказе", text: $text, axis: .vertical) }
                Section("Фото (необязательно)") {
                    PhotosPicker(selection: $pickerItems, maxSelectionCount: 3, matching: .images) {
                        Label("Добавить фото", systemImage: "photo.on.rectangle")
                    }
                    if !images.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Array(images.enumerated()), id: \.offset) { _, img in
                                    Image(uiImage: img).resizable().scaledToFill()
                                        .frame(width: 70, height: 70).clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                    }
                }
                Button(action: send) { HStack { Spacer(); if sending { ProgressView() } else { Text("Опубликовать").bold() }; Spacer() } }.disabled(sending)
            }
            .navigationTitle("Отзыв").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
            .onChange(of: pickerItems) { items in
                Task {
                    var imgs: [UIImage] = []
                    for item in items.prefix(3) {
                        if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) { imgs.append(ui) }
                    }
                    await MainActor.run { images = imgs }
                }
            }
        }
    }
    private func send() {
        sending = true
        let photos = images.compactMap { ReviewImage.base64($0) }
        Task {
            try? await API.shared.postVoid("api/v1/reviews", body: ReviewBody(shopId: nil, orderId: orderId, ratingOverall: rating, text: text.isEmpty ? nil : text, photos: photos.isEmpty ? nil : photos))
            await MainActor.run { dismiss() }
        }
    }
}

/// Жалоба по заказу (Фаза 3+): POST /api/v1/complaints (эндпоинт существовал, UI не было).
struct ComplaintSheet: View {
    let orderId: Int
    let shopName: String?
    @Environment(\.dismiss) private var dismiss
    @State private var reason = "quality"
    @State private var text = ""
    @State private var sending = false
    private let reasons: [(String, String)] = [
        ("quality", "Качество товара/блюда"),
        ("delivery", "Проблема с доставкой"),
        ("service", "Обслуживание"),
        ("wrong_items", "Не тот состав заказа"),
        ("other", "Другое"),
    ]
    var body: some View {
        NavigationStack {
            Form {
                if let n = shopName { Section { HStack { Text("Заведение"); Spacer(); Text(n).foregroundColor(.secondary) } } }
                Section("Причина") {
                    Picker("Причина", selection: $reason) {
                        ForEach(reasons, id: \.0) { r in Text(r.1).tag(r.0) }
                    }.pickerStyle(.inline).labelsHidden()
                }
                Section("Что случилось?") {
                    TextField("Опишите проблему", text: $text, axis: .vertical).lineLimit(3...6)
                }
                Button(action: send) {
                    HStack { Spacer(); if sending { ProgressView() } else { Text("Отправить жалобу").bold() }; Spacer() }
                }.disabled(sending || text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .navigationTitle("Жалоба").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
        }
    }
    private func send() {
        sending = true
        Task {
            // target_type='order' — модератор увидит контекст заказа в админке жалоб.
            try? await API.shared.postVoid("api/v1/complaints", body: ComplaintFullBody(targetType: "order", targetId: orderId, reason: reason, text: text))
            await MainActor.run { Haptics.success(); dismiss() }
        }
    }
}
