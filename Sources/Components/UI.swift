import SwiftUI

/// Картинка из API с плейсхолдером.
struct RemoteImage: View {
    let path: String?
    var contentMode: ContentMode = .fill
    var body: some View {
        AsyncImage(url: API.imageURL(path)) { phase in
            switch phase {
            case .success(let img): img.resizable().aspectRatio(contentMode: contentMode)
            case .failure: placeholder
            case .empty: ZStack { placeholder; ProgressView() }
            @unknown default: placeholder
            }
        }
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
