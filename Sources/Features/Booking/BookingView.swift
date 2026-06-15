import SwiftUI

struct BookingView: View {
    let shopSlug: String
    let shopName: String?
    @State private var services: [ServiceItem] = []
    @State private var loading = true
    var body: some View {
        Group {
            if loading { LoadingView() }
            else if services.isEmpty { EmptyBox(icon: "📅", title: "Услуг нет") }
            else {
                List(services) { s in
                    NavigationLink { SlotsView(service: s) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.name ?? "—").font(.headline)
                            if let d = s.description, !d.isEmpty { Text(d).font(.caption).foregroundColor(.secondary).lineLimit(2) }
                            HStack {
                                Text(Money.rub(s.price)).foregroundColor(Brand.accent).bold()
                                if let m = s.durationMin { Text("· \(m) мин").font(.caption).foregroundColor(.secondary) }
                            }
                        }.padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle(shopName ?? "Запись").navigationBarTitleDisplayMode(.inline)
        .task {
            do { let r: ServicesResponse = try await API.shared.get("api/v1/shops/\(shopSlug)/services"); services = r.services ?? [] }
            catch {}; loading = false
        }
    }
}

struct SlotsView: View {
    let service: ServiceItem
    @State private var slots: [Slot] = []
    @State private var loading = true
    @State private var booking: Int?
    @State private var bookedSlot: Int?
    var body: some View {
        Group {
            if loading { LoadingView() }
            else if slots.isEmpty { EmptyBox(icon: "🕐", title: "Свободных слотов нет") }
            else {
                List(slots) { slot in
                    Button { book(slot) } label: {
                        HStack {
                            Text(timeLabel(slot)).foregroundColor(Brand.text)
                            Spacer()
                            if bookedSlot == slot.id { Text("Записан ✓").foregroundColor(Brand.green) }
                            else if booking == slot.id { ProgressView() }
                            else { Image(systemName: "chevron.right").foregroundColor(.secondary) }
                        }
                    }
                }
            }
        }
        .navigationTitle(service.name ?? "Слоты").navigationBarTitleDisplayMode(.inline)
        .task { do { slots = try await API.shared.list("api/v1/services/\(service.id)/slots") } catch {}; loading = false }
    }
    private func timeLabel(_ s: Slot) -> String { DateFmt.short(s.timeStart) }
    private func book(_ slot: Slot) {
        booking = slot.id
        Task {
            do { try await API.shared.postVoid("api/v1/appointments", body: AppointmentBody(slotId: slot.id))
                await MainActor.run { bookedSlot = slot.id; booking = nil } }
            catch { await MainActor.run { booking = nil } }
        }
    }
}
