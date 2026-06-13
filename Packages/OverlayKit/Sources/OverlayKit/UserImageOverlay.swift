import SwiftUI

/// 用户从图库选的图作为构图蒙版（F-11）。Flutter 默认透明度 0.5。
///
/// 横向（landscape）图片自动旋转 90° 匹配竖屏取景框（对应 Flutter `RotatedBox`）。
public struct UserImageOverlay: View {
    let image: UIImage?
    let opacity: Double
    let isLandscape: Bool

    public init(image: UIImage?, opacity: Double, isLandscape: Bool = false) {
        self.image = image
        self.opacity = opacity
        self.isLandscape = isLandscape
    }

    public var body: some View {
        if let img = image {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
                .rotationEffect(isLandscape ? .degrees(90) : .degrees(0))
                .opacity(opacity)
                .allowsHitTesting(false)
                .clipped()
        }
    }

    public static func detectLandscape(_ image: UIImage) -> Bool {
        image.size.width > image.size.height
    }
}
