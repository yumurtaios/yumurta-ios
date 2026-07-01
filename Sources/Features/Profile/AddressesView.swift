import SwiftUI

struct AddressesView: View {
    @State private var items: [Address] = []
    @State private var loading = true
    @State private var showAdd = false
    var body: some View {
        Group {
            if loading { ListRowsSkeleton() }
            else if items.isEmpty { EmptyBox(icon: "📍", title: "Адресов нет") }
            else {
                List {
                    ForEach(items) { a in
                        VStack(alignment: .leading) {
                            Text(a.label ?? "Адрес").bold()
                            Text(a.display).font(.subheadline).foregroundColor(.secondary)
                        }
                    }.onDelete(perform: remove)
                }
            }
        }
        .navigationTitle("Адреса").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { showAdd = true } label: { Image(systemName: "plus") } } }
        .sheet(isPresented: $showAdd, onDismiss: { Task { await load() } }) { AddAddressView() }
        .task { await load() }
    }
    private func load() async { do { items = try await API.shared.list("api/v1/profile/addresses") } catch {}; loading = false }
    private func remove(_ idx: IndexSet) {
        for i in idx { let id = items[i].id; Task { try? await API.shared.deleteVoid("api/v1/profile/addresses/\(id)") } }
        items.remove(atOffsets: idx)
    }
}

struct AddAddressView: View {
    @Environment(\.dismiss) var dismiss
    @State private var label = "Дом"
    @State private var street = ""
    @State private var house = ""
    @State private var apartment = ""
    @State private var entrance = ""
    @State private var floor = ""
    @State private var intercom = ""
    @State private var lat: Double?
    @State private var lng: Double?
    @State private var suggestions: [AddrSuggest] = []
    @State private var suggestTask: Task<Void, Never>?
    @State private var suppress = false
    @State private var saving = false
    @State private var error: String?
    private var cityName: String { Session.shared.cityName ?? "" }

    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("Название (Дом, Работа…)", text: $label) }
                Section("Адрес") {
                    if !cityName.isEmpty { HStack { Text("Город"); Spacer(); Text(cityName).foregroundColor(.secondary) } }
                    TextField("Улица и дом", text: $street).onChange(of: street) { v in scheduleSuggest(v) }
                    ForEach(suggestions) { s in
                        Button { pick(s) } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "mappin.circle").foregroundColor(.secondary)
                                Text(s.value ?? "").foregroundColor(.primary); Spacer()
                            }
                        }
                    }
                    TextField("Дом", text: $house)
                    TextField("Квартира (по желанию)", text: $apartment).keyboardType(.numbersAndPunctuation)
                    TextField("Подъезд (по желанию)", text: $entrance).keyboardType(.numbersAndPunctuation)
                    TextField("Этаж (по желанию)", text: $floor).keyboardType(.numbersAndPunctuation)
                    TextField("Домофон (по желанию)", text: $intercom).keyboardType(.numbersAndPunctuation)
                }
                if let e = error { Text(e).foregroundColor(.red).font(.caption) }
                Section {
                    Button(action: save) { HStack { Spacer(); if saving { ProgressView() } else { Text("Сохранить").bold() }; Spacer() } }.disabled(saving)
                }
            }
            .navigationTitle("Новый адрес").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
        }
    }

    private func scheduleSuggest(_ text: String) {
        suggestTask?.cancel()
        if suppress { suppress = false; suggestions = []; return }
        let q = text.trimmingCharacters(in: .whitespaces)
        guard q.count >= 3 else { suggestions = []; return }
        let query = cityName.isEmpty ? q : "\(cityName), \(q)"
        suggestTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if Task.isCancelled { return }
            let res: [AddrSuggest] = (try? await API.shared.get("api/address/suggest", query: ["q": query])) ?? []
            if Task.isCancelled { return }
            await MainActor.run { suggestions = res }
        }
    }
    private func pick(_ s: AddrSuggest) {
        suppress = true
        street = s.street ?? street
        if let h = s.house, !h.isEmpty { house = h }
        lat = s.lat; lng = s.lng
        suggestions = []
    }
    private func save() {
        if street.trimmingCharacters(in: .whitespaces).isEmpty { error = "Укажите улицу и дом"; return }
        if lat == nil || lng == nil { error = "Выберите адрес из подсказок"; return }
        saving = true
        let body = AddressBody(label: label, city: cityName.isEmpty ? nil : cityName, street: street, house: house.isEmpty ? nil : house,
                               apartment: apartment.isEmpty ? nil : apartment, entrance: entrance.isEmpty ? nil : entrance,
                               floor: floor.isEmpty ? nil : floor, intercom: intercom.isEmpty ? nil : intercom, lat: lat, lng: lng)
        Task { try? await API.shared.postVoid("api/v1/profile/addresses", body: body); await MainActor.run { dismiss() } }
    }
}
