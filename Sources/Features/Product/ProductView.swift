import SwiftUI

struct ProductRoute: Hashable { let id: Int; let shopId: Int?; let shopName: String? }

struct ProductView: View {
    let route: ProductRoute
    @EnvironmentObject var cart: Cart
    @Environment(\.dismiss) var dismiss
    @State private var detail: ProductDetail?
    @State private var selected: Set<Int> = []
    @State private var loading = true
    @State private var error: String?
    @State private var added = false
    @State private var isFav = false
    @State private var related: [Product] = []
    @State private var photoIndex = 0
    @State private var showGallery = false
    @State private var qty: Double = 1

    var body: some View {
        Group {
            if loading { LoadingView() }
            else if let e = error { ErrorBox(message: e) { Task { await load() } } }
            else if let d = detail {
                ScrollView {
                    TabView(selection: $photoIndex) {
                        ForEach(Array((d.photos ?? []).enumerated()), id: \.offset) { i, ph in
                            RemoteImage(path: ph.pathWebp).frame(maxWidth: .infinity).tag(i)
                        }
                    }
                    .tabViewStyle(.page).frame(height: 280).background(Color(.tertiarySystemFill))
                    .onTapGesture { if !(d.photos ?? []).isEmpty { showGallery = true } }
                    .fullScreenCover(isPresented: $showGallery) {
                        PhotoGalleryView(photos: (d.photos ?? []).compactMap { $0.pathWebp }, startIndex: photoIndex)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text(d.name ?? "—").font(.title2).bold()
                        if d.isHalal == true {
                            Text("Халяль").font(.caption2).bold().foregroundColor(.white)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Color(red: 0.07, green: 0.48, blue: 0.29)).clipShape(Capsule())
                        }
                        Text(Money.rub(d.price)).font(.title3).bold().foregroundColor(Brand.accent)
                        if let desc = d.description, !desc.isEmpty { Text(desc).foregroundColor(.secondary) }
                        if let combo = d.comboItems, !combo.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("В НАБОР ВХОДИТ").font(.caption).bold().foregroundColor(.secondary)
                                ForEach(Array(combo.enumerated()), id: \.offset) { _, it in
                                    HStack(spacing: 10) {
                                        RemoteImage(path: it.photo).frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 8))
                                        Text(it.name ?? "—").foregroundColor(Brand.text)
                                        Spacer(minLength: 0)
                                        if let q = it.qty, q > 1 { Text("×\(q)").foregroundColor(.secondary) }
                                    }
                                }
                            }
                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        if let sname = d.shopName, !sname.isEmpty {
                            NavigationLink {
                                ShopView(shop: Shop(id: d.shopId ?? 0, slug: d.shopSlug, name: d.shopName, logo: nil, cover: nil, banner: nil, rating: nil, category: nil, deliveryTime: nil, isOpen: nil, shopMode: nil, address: nil))
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "storefront.fill").foregroundColor(Brand.accent)
                                    Text(sname).bold().foregroundColor(Brand.accent)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                                }.padding(12).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 12))
                            }.buttonStyle(.plain)
                        }
                        ForEach(d.modifierGroups ?? []) { g in
                            Divider()
                            Text((g.name ?? "Добавки").uppercased()).font(.caption).bold().foregroundColor(.secondary)
                            ForEach(g.options ?? []) { opt in
                                Button { toggle(opt.id) } label: {
                                    HStack {
                                        Image(systemName: selected.contains(opt.id) ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(selected.contains(opt.id) ? Brand.accent : .secondary)
                                        if let ph = opt.photoWebp, !ph.isEmpty {
                                            RemoteImage(path: ph).frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 8))
                                        }
                                        Text(opt.name ?? "").foregroundColor(Brand.text)
                                        Spacer()
                                        if let pr = opt.price, pr > 0 { Text("+\(Money.rub(pr))").foregroundColor(.secondary) }
                                    }
                                }
                            }
                        }
                        if !related.isEmpty {
                            Divider()
                            Text("С ЭТИМ ЧАСТО БЕРУТ").font(.caption).bold().foregroundColor(.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(related.prefix(12)) { p in
                                        NavigationLink {
                                            ProductView(route: ProductRoute(id: p.id, shopId: p.shopId, shopName: d.shopName))
                                        } label: {
                                            VStack(alignment: .leading, spacing: 4) {
                                                RemoteImage(path: p.photo).frame(width: 120, height: 120).clipped().clipShape(RoundedRectangle(cornerRadius: 10))
                                                Text(p.name ?? "—").font(.caption).foregroundColor(Brand.text).lineLimit(2)
                                                    .frame(width: 120, alignment: .leading)
                                                Text(Money.rub(p.price)).font(.caption).bold().foregroundColor(Brand.accent)
                                            }.frame(width: 120)
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }.padding()
                }
                .safeAreaInset(edge: .bottom) { addBar(d) }
            }
        }
        .background(Brand.bg.ignoresSafeArea())
        .navigationTitle(route.shopName ?? "").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) {
            Button { toggleFav() } label: { Image(systemName: isFav ? "heart.fill" : "heart").foregroundColor(Brand.accent) }.accessibilityLabel(isFav ? "Убрать из избранного" : "Добавить в избранное")
        } }
        .task { if loading { await load() }; await loadFav() }
    }

    private func addBar(_ d: ProductDetail) -> some View {
        let extra = (d.modifierGroups ?? []).flatMap { $0.options ?? [] }.filter { selected.contains($0.id) }.reduce(0) { $0 + ($1.price ?? 0) }
        let presets = (d.qtyPresets ?? "").split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }.filter { $0 > 0 }.sorted()
        let weight = ["кг", "г", "kg", "g", "л", "l", "мл", "ml"].contains((d.unit ?? "").trimmingCharacters(in: .whitespaces).lowercased())
        let isFrac = (d.qtyFractional ?? 0) == 1 || (d.qtyStep ?? 0) > 0 || !presets.isEmpty || weight
        let stepv = presets.first ?? ((d.qtyStep ?? 0) > 0 ? (d.qtyStep ?? 0.1) : (isFrac ? 0.1 : 1))
        let lineTotal = ((d.price ?? 0) + extra) * qty
        return VStack(spacing: 10) {
            if presets.count >= 2 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(presets, id: \.self) { v in
                            let sel = abs(qty - v) < 0.0001
                            Button { Haptics.selection(); qty = v } label: {
                                Text(fmtQty(v, d.unit)).bold().padding(.horizontal, 16).padding(.vertical, 10)
                                    .background(sel ? Brand.accent : Color(.tertiarySystemFill))
                                    .foregroundColor(sel ? .white : .primary)
                                    .clipShape(Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                }
            } else if isFrac || stepv != 1 {
                HStack(spacing: 16) {
                    Button { let nq = ((qty - stepv) * 1000).rounded() / 1000; if nq >= stepv { qty = nq; Haptics.selection() } } label: { Image(systemName: "minus.circle.fill").font(.title2).foregroundColor(Brand.accent) }
                    Text(fmtQty(qty, d.unit)).bold().frame(minWidth: 70)
                    Button { qty = ((qty + stepv) * 1000).rounded() / 1000; Haptics.selection() } label: { Image(systemName: "plus.circle.fill").font(.title2).foregroundColor(Brand.accent) }
                    Spacer()
                }
            }
            Button {
                let opts = (d.modifierGroups ?? []).flatMap { $0.options ?? [] }
                cart.add(product: d, modifierIds: Array(selected), options: opts,
                         shopId: route.shopId ?? d.shopId ?? 0, shopName: route.shopName ?? d.shopName, qty: qty)
                added = true
                Haptics.success()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { dismiss() }
            } label: {
                Text(added ? "Добавлено ✓" : "Добавить в корзину — \(Money.rub(lineTotal))")
                    .bold().frame(maxWidth: .infinity).padding()
                    .background(added ? Brand.green : Brand.accent).foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }.padding().background(.bar)
    }

    private func toggle(_ id: Int) { Haptics.selection(); if selected.contains(id) { selected.remove(id) } else { selected.insert(id) } }

    private func loadFav() async {
        if let ids: [Int] = try? await API.shared.list("api/v1/product-favorites/ids") { isFav = ids.contains(route.id) }
    }
    private func toggleFav() {
        isFav.toggle()
        Task {
            if isFav { try? await API.shared.postVoid("api/v1/product-favorites/\(route.id)") }
            else { try? await API.shared.deleteVoid("api/v1/product-favorites/\(route.id)") }
        }
    }
    private func load() async {
        loading = true; error = nil
        do {
            let d: ProductDetail = try await API.shared.get("api/v1/products/\(route.id)")
            detail = d
            let ps0 = (d.qtyPresets ?? "").split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }.filter { $0 > 0 }.sorted()
            qty = ps0.first ?? ((d.qtyStep ?? 0) > 0 ? (d.qtyStep ?? 1) : 1)
            Track.viewItem(id: d.id, name: d.name, price: d.price)
            RecentStore.add(RecentProduct(id: d.id, name: d.name ?? "", photo: d.photos?.first?.pathWebp,
                                          price: d.price, shopId: d.shopId, shopName: d.shopName))
            Task { @MainActor in
                if let list: [Product] = try? await API.shared.list("api/v1/products/\(d.id)/recommended") {
                    related = list.filter { $0.id != d.id }
                }
            }
        }
        catch { self.error = error.localizedDescription }
        loading = false
    }
}
