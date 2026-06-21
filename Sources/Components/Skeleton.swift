import SwiftUI

/// Эффект мерцания для плейсхолдеров загрузки.
struct Shimmer: ViewModifier {
    @State private var move = false
    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.45), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: geo.size.width)
                    .offset(x: move ? geo.size.width : -geo.size.width)
                }
                .mask(content)
            )
            .onAppear {
                withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) { move = true }
            }
    }
}
extension View { func shimmering() -> some View { modifier(Shimmer()) } }

/// Прямоугольный плейсхолдер.
struct SkeletonBox: View {
    var height: CGFloat = 16
    var corner: CGFloat = 8
    var body: some View {
        RoundedRectangle(cornerRadius: corner).fill(Brand.chip).frame(height: height).shimmering()
    }
}

/// Скелетон списка заведений (главный экран).
struct ShopListSkeleton: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(0..<5, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 0) {
                        Rectangle().fill(Brand.chip).frame(height: 150).shimmering()
                        HStack(spacing: 12) {
                            Circle().fill(Brand.chip).frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 6) {
                                SkeletonBox(height: 14).frame(width: 150)
                                SkeletonBox(height: 10).frame(width: 90)
                            }
                            Spacer()
                        }.padding(12)
                    }
                    .background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }.padding()
        }
        .disabled(true)
    }
}


/// Скелетон сетки товаров (заведение, каталог).
struct ProductGridSkeleton: View {
    private let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    var body: some View {
        ScrollView {
            LazyVGrid(columns: cols, spacing: 12) {
                ForEach(0..<6, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 8) {
                        Rectangle().fill(Brand.chip).frame(height: 130).shimmering()
                        SkeletonBox(height: 12).frame(width: 100)
                        SkeletonBox(height: 12).frame(width: 60)
                    }
                    .padding(8).background(Brand.card).clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }.padding()
        }.disabled(true)
    }
}


/// Скелетон списка заказов.
struct OrdersListSkeleton: View {
    var body: some View {
        List(0..<6, id: \.self) { _ in
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 10).fill(Brand.chip).frame(width: 44, height: 44).shimmering()
                VStack(alignment: .leading, spacing: 6) {
                    SkeletonBox(height: 13).frame(width: 160)
                    SkeletonBox(height: 11).frame(width: 100)
                }
                Spacer()
                SkeletonBox(height: 13).frame(width: 50)
            }
            .padding(.vertical, 4)
        }
        .listStyle(.plain).disabled(true)
    }
}

/// Скелетон профиля.
struct ProfileSkeleton: View {
    var body: some View {
        VStack(spacing: 16) {
            Circle().fill(Brand.chip).frame(width: 72, height: 72).shimmering()
            SkeletonBox(height: 16).frame(width: 140)
            SkeletonBox(height: 12).frame(width: 100)
            VStack(spacing: 10) {
                ForEach(0..<6, id: \.self) { _ in SkeletonBox(height: 44, corner: 12) }
            }.padding(.top, 12)
        }.padding()
    }
}


/// Универсальный скелетон списка строк (уведомления, адреса, возвраты и т.п.).
struct ListRowsSkeleton: View {
    var rows: Int = 6
    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 8).fill(Brand.chip).frame(width: 38, height: 38).shimmering()
                    VStack(alignment: .leading, spacing: 6) {
                        SkeletonBox(height: 13).frame(maxWidth: .infinity)
                        SkeletonBox(height: 10).frame(width: 120)
                    }
                }
            }
            Spacer()
        }
        .padding()
        .disabled(true)
    }
}
