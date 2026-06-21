import UIKit

/// Уменьшение и кодирование фото отзыва в base64 (JPEG), чтобы не слать тяжёлые файлы.
enum ReviewImage {
    static func base64(_ image: UIImage, maxSide: CGFloat = 1000, quality: CGFloat = 0.6) -> String? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, maxSide / max(size.width, size.height))
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
        guard let jpeg = resized.jpegData(compressionQuality: quality) else { return nil }
        return jpeg.base64EncodedString()
    }
}
