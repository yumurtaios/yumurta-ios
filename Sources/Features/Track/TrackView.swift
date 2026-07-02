import SwiftUI
import MapKit

struct CourierPoint: Identifiable { let id = UUID(); let coordinate: CLLocationCoordinate2D }

struct TrackView: View {
    let orderId: Int
    @State private var track: TrackData?
    @State private var region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 55.75, longitude: 37.61),
                                                   span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02))
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var timer: Timer?

    var body: some View {
        VStack(spacing: 0) {
            if let t = track, let lat = t.courierLat, let lng = t.courierLng {
                Map(coordinateRegion: $region, annotationItems: [CourierPoint(coordinate: .init(latitude: lat, longitude: lng))]) { p in
                    MapMarker(coordinate: p.coordinate, tint: Brand.accent)
                }.frame(height: 220)
            }
            HStack {
                StatusBadge(status: track?.status)
                Spacer()
                if let eta = track?.etaMinutes { Label("~\(eta) мин", systemImage: "clock") .font(.subheadline)}
            }.padding()
            Divider()
            // Чат
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(messages) { m in ChatBubble(message: m) }
                    }.padding()
                }
                .onChange(of: messages.count) { _ in
                    if let last = messages.last { withAnimation { proxy.scrollTo(last.stableId, anchor: .bottom) } }
                }
            }
            HStack {
                TextField("Сообщение заведению…", text: $draft).textFieldStyle(.roundedBorder)
                Button { send() } label: { Image(systemName: "paperplane.fill") }.disabled(draft.isEmpty)
            }.padding()
        }
        .navigationTitle("Отслеживание").navigationBarTitleDisplayMode(.inline)
        .task {
            await load()
            timer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { _ in Task { await load() } }
        }
        .onDisappear { timer?.invalidate() }
    }

    /// Максимальный id полученного сообщения — для инкрементального polling (Фаза 1.10).
    @State private var lastChatId = 0

    private func load() async {
        if let t: TrackData = try? await API.shared.get("api/v1/orders/\(orderId)/track") {
            track = t
            if let lat = t.courierLat, let lng = t.courierLng {
                // Сглаживание маркера (Фаза 3.8): плавно перемещаем центр карты между
                // опросами (8с) вместо скачка. ETA (t.etaMinutes) уже показывается в шапке.
                withAnimation(.easeInOut(duration: 1.0)) {
                    region.center = CLLocationCoordinate2D(latitude: lat, longitude: lng)
                }
            }
        }
        // ?after_id=N (аддитивно): первый запрос — вся история, дальше только новые.
        let path = lastChatId > 0
            ? "api/v1/orders/\(orderId)/chat?after_id=\(lastChatId)"
            : "api/v1/orders/\(orderId)/chat"
        if let m: [ChatMessage] = try? await API.shared.list(path), !m.isEmpty {
            if lastChatId == 0 { messages = m } else { messages.append(contentsOf: m) }
            lastChatId = max(lastChatId, m.compactMap { $0.id }.max() ?? 0)
        }
    }
    private func send() {
        let text = draft; draft = ""
        Task {
            try? await API.shared.postVoid("api/v1/orders/\(orderId)/chat", body: ["message": text])
            await load()
        }
    }
}

struct ChatBubble: View {
    let message: ChatMessage
    private var mine: Bool { message.sender == "client" }
    var body: some View {
        HStack {
            if mine { Spacer() }
            VStack(alignment: mine ? .trailing : .leading, spacing: 2) {
                Text(message.message ?? "").padding(10)
                    .background(mine ? Brand.accent : Brand.card)
                    .foregroundColor(mine ? .white : Brand.text)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                Text(DateFmt.time(message.createdAt)).font(.caption2).foregroundColor(.secondary)
            }
            if !mine { Spacer() }
        }
        .id(message.stableId)
    }
}
