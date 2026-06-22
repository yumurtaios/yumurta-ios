import SwiftUI

/// Полноэкранный просмотр фото с зумом (двойной тап + щипок) и листанием.
struct PhotoGalleryView: View {
    let photos: [String]
    var startIndex: Int = 0
    @Environment(\.dismiss) private var dismiss
    @State private var index: Int = 0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            TabView(selection: $index) {
                ForEach(Array(photos.enumerated()), id: \.offset) { i, path in
                    ZoomableImageView(url: API.imageURL(path)).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .automatic : .never))
            .ignoresSafeArea()

            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.headline).foregroundColor(.white)
                    .padding(12).background(.ultraThinMaterial, in: Circle())
            }
            .padding()
        }
        .onAppear { index = min(max(startIndex, 0), max(photos.count - 1, 0)) }
        .statusBarHidden(true)
    }
}

private struct ZoomableImageView: View {
    let url: URL?
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let img):
                img.resizable().scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { v in scale = max(1, min(lastScale * v, 5)) }
                            .onEnded { _ in lastScale = scale }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.spring(response: 0.3)) {
                            scale = scale > 1 ? 1 : 2.5
                            lastScale = scale
                        }
                    }
            case .failure:
                Image(systemName: "photo").font(.largeTitle).foregroundColor(.white.opacity(0.4))
            default:
                ProgressView().tint(.white)
            }
        }
    }
}
