import SwiftUI

struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var page = 0

    private let slides: [(icon: String, title: String, text: String)] = [
        ("storefront.fill", "Добро пожаловать в Yumurta", "Рестораны, магазины и услуги вашего города — в одном приложении"),
        ("bag.fill", "Заказывайте легко", "Добавляйте в корзину, выбирайте адрес и оформляйте заказ в пару тапов"),
        ("bell.badge.fill", "Будьте в курсе", "Уведомления о статусе заказа — от готовки до доставки"),
        ("heart.fill", "Сохраняйте любимое", "Избранные товары и заведения всегда под рукой")
    ]

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(slides.indices, id: \.self) { i in
                    VStack(spacing: 24) {
                        Image(systemName: slides[i].icon)
                            .font(.system(size: 88)).foregroundColor(Brand.accent)
                        Text(slides[i].title)
                            .font(.title).bold().multilineTextAlignment(.center)
                        Text(slides[i].text)
                            .font(.body).foregroundColor(.secondary)
                            .multilineTextAlignment(.center).padding(.horizontal, 32)
                    }
                    .padding()
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            Button(page < slides.count - 1 ? "Далее" : "Начать") {
                Haptics.light()
                if page < slides.count - 1 { withAnimation { page += 1 } }
                else { Haptics.success(); onFinish() }
            }
            .font(.headline).frame(maxWidth: .infinity).padding()
            .background(Brand.accent).foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal)

            Button("Пропустить") { onFinish() }
                .font(.subheadline).foregroundColor(.secondary)
                .padding(.vertical, 12)
        }
        .background(Brand.bg.ignoresSafeArea())
    }
}
