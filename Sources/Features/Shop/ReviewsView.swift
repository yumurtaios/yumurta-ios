import SwiftUI

/// Список отзывов заведения: GET /api/v1/shops/{slug}/reviews
struct ReviewsView: View {
    let slug: String
    let shopName: String?
    @State private var items: [Review] = []
    @State private var loading = true
    @State private var error: String?

    var body: some View {
        Group {
            if loading { LoadingView() }
            else if let e = error { ErrorBox(message: e) { Task { await load() } } }
            else if items.isEmpty {
                EmptyBox(icon: "⭐️", title: "Отзывов пока нет", subtitle: "Будьте первым, кто оставит отзыв")
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(items) { r in ReviewRow(review: r) }
                    }.padding()
                }
            }
        }
        .background(Brand.bg.ignoresSafeArea())
        .navigationTitle("Отзывы").navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        loading = true; error = nil
        do { items = try await API.shared.list("api/v1/shops/\(slug)/reviews") }
        catch { self.error = error.localizedDescription }
        loading = false
    }
}

private struct ReviewRow: View {
    let review: Review
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(review.author ?? "Гость").font(.subheadline).bold().foregroundColor(Brand.text)
                if (review.isVerified ?? 0) == 1 {
                    Image(systemName: "checkmark.seal.fill").foregroundColor(.green).font(.caption)
                }
                Spacer()
                if let rating = review.ratingOverall {
                    HStack(spacing: 2) {
                        ForEach(0..<5, id: \.self) { i in
                            Image(systemName: i < rating ? "star.fill" : "star")
                                .font(.caption2).foregroundColor(.orange)
                        }
                    }
                }
            }
            if let t = review.text, !t.isEmpty {
                Text(t).font(.subheadline).foregroundColor(Brand.text)
            }
            if let photos = review.photos, !photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(photos, id: \.self) { ph in
                            RemoteImage(path: ph).frame(width: 90, height: 90).clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
            // Ответ организации (Фаза 2.4)
            if let reply = review.reply, !reply.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ответ организации").font(.caption).bold().foregroundColor(Brand.accent)
                    Text(reply).font(.caption).foregroundColor(Brand.text)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Brand.card)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            if let d = review.createdAt, !d.isEmpty {
                Text(d).font(.caption2).foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
