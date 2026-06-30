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
    @State private var label = "Дом"; @State private var city = ""; @State private var street = ""
    @State private var house = ""; @State private var apartment = ""; @State private var entrance = ""; @State private var floor = ""
    @State private var saving = false
    var body: some View {
        NavigationStack {
            Form {
                TextField("Название (Дом, Работа…)", text: $label)
                TextField("Город", text: $city); TextField("Улица", text: $street)
                TextField("Дом", text: $house); TextField("Квартира", text: $apartment)
                TextField("Подъезд", text: $entrance); TextField("Этаж", text: $floor)
                Button(action: save) { HStack { Spacer(); if saving { ProgressView() } else { Text("Сохранить").bold() }; Spacer() } }.disabled(saving)
            }
            .navigationTitle("Новый адрес").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
        }
    }
    private func save() {
        saving = true
        let body = AddressBody(label: label, city: city, street: street, house: house,
                               apartment: apartment, entrance: entrance, floor: floor, lat: nil, lng: nil)
        Task { try? await API.shared.postVoid("api/v1/profile/addresses", body: body); await MainActor.run { dismiss() } }
    }
}
