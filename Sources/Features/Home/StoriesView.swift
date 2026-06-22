import SwiftUI

/// Полноэкранный просмотр историй (Instagram-стиль): полоски прогресса,
/// автопереключение, тап влево/вправо, свайп вниз — закрыть.
struct StoriesView: View {
    let stories: [Banner]
    @State var index: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var progress: CGFloat = 0
    @State private var timer: Timer?
    private let perStory: Double = 5

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            if stories.indices.contains(index) {
                AsyncImage(url: API.imageURL(stories[index].image)) { phase in
                    switch phase {
                    case .success(let img): img.resizable().scaledToFit()
                    case .failure: Image(systemName: "photo").font(.largeTitle).foregroundColor(.white.opacity(0.4))
                    default: ProgressView().tint(.white)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Зоны нажатия: слева — назад, справа — вперёд
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture { back() }
                Color.clear.contentShape(Rectangle()).onTapGesture { advance() }
            }
            .ignoresSafeArea()

            VStack(spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(stories.indices, id: \.self) { i in
                        GeometryReader { geo in
                            Capsule().fill(Color.white.opacity(0.3))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(Color.white)
                                        .frame(width: geo.size.width * (i < index ? 1 : (i == index ? progress : 0)))
                                }
                        }.frame(height: 3)
                    }
                }
                HStack {
                    if let t = stories.indices.contains(index) ? stories[index].title : nil {
                        Text(t).font(.subheadline).bold().foregroundColor(.white)
                    }
                    Spacer()
                    Button { close() } label: {
                        Image(systemName: "xmark").font(.headline).foregroundColor(.white)
                    }
                }
            }
            .padding(.horizontal).padding(.top, 8)

            if let link = (stories.indices.contains(index) ? stories[index].link : nil), let url = URL(string: link) {
                VStack {
                    Spacer()
                    Button { close(); openURL(url) } label: {
                        Text("Подробнее").bold().frame(maxWidth: .infinity).padding()
                            .background(.white).foregroundColor(.black).clipShape(Capsule())
                    }.padding()
                }
            }
        }
        .gesture(DragGesture().onEnded { if $0.translation.height > 100 { close() } })
        .onAppear { startTimer() }
        .onDisappear { timer?.invalidate() }
        .statusBarHidden(true)
    }

    private func startTimer() {
        timer?.invalidate(); progress = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { _ in
            progress += 0.02 / perStory
            if progress >= 1 { advance() }
        }
    }
    private func advance() {
        if index < stories.count - 1 { index += 1; startTimer() } else { close() }
    }
    private func back() {
        if index > 0 { index -= 1 }; startTimer()
    }
    private func close() { timer?.invalidate(); dismiss() }
}
