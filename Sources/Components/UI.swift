import SwiftUI
import UIKit

/// Простой кэш картинок в памяти: грузим один раз за сессию, дальше — мгновенно.
final class ImageMemoryCache {
    static let shared = NSCache<NSURL, UIImage>()
}

/// Картинка из API с плейсхолдером и кэшированием.
struct RemoteImage: View {
    let path: String?
    var contentMode: ContentMode = .fill
    @State private var image: UIImage?
    @State private var failed = false
    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode)
            } else if failed {
                placeholder
            } else {
                ZStack { placeholder; ProgressView() }
            }
        }
        .task(id: path) { await load() }
    }
    private func load() async {
        image = nil; failed = false
        guard let url = API.imageURL(path) else { failed = true; return }
        if let cached = ImageMemoryCache.shared.object(forKey: url as NSURL) { image = cached; return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let ui = UIImage(data: data) {
                ImageMemoryCache.shared.setObject(ui, forKey: url as NSURL)
                image = ui
            } else { failed = true }
        } catch { failed = true }
    }
    private var placeholder: some View {
        Rectangle().fill(Color(.tertiarySystemFill))
            .overlay(Image(systemName: "photo").foregroundColor(.secondary))
    }
}

struct LoadingView: View {
    var body: some View { ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity) }
}

struct ErrorBox: View {
    let message: String
    var retry: (() -> Void)?
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundColor(.secondary)
            Text(message).foregroundColor(.secondary).multilineTextAlignment(.center)
            if let retry = retry { Button("Повторить", action: retry).buttonStyle(.borderedProminent).tint(Brand.accent) }
        }.padding().frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EmptyBox: View {
    let icon: String; let title: String; var subtitle: String? = nil
    var body: some View {
        VStack(spacing: 8) {
            Text(icon).font(.system(size: 44))
            Text(title).font(.headline)
            if let s = subtitle { Text(s).font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).padding()
    }
}

/// Бейдж статуса заказа.
struct StatusBadge: View {
    let status: String?
    var body: some View {
        let c = color
        Text(OrderStatus.label(status))
            .font(.caption).bold().foregroundColor(c)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(c.opacity(0.15)).clipShape(Capsule())
    }
    private var color: Color {
        switch status {
        case "done", "delivered", "completed", "ready", "cooked": return Brand.green
        case "cancelled", "canceled": return Brand.red
        default: return Brand.accent
        }
    }
}
