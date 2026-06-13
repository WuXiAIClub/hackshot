import SwiftUI
import UIKit

/// 拍后照片预览页（F-06 后续）。保存 / 重拍 两个按钮。
public struct PhotoPreviewSheet: View {
    public let image: UIImage
    public let onSave: () -> Void
    public let onRetake: () -> Void
    @Environment(\.dismiss) private var dismiss

    public init(image: UIImage,
                onSave: @escaping () -> Void,
                onRetake: @escaping () -> Void) {
        self.image = image
        self.onSave = onSave
        self.onRetake = onRetake
    }

    public var body: some View {
        ZStack {
            OverlayTokens.bg.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: .infinity)
                    .padding(.top, 20)

                HStack(spacing: 24) {
                    Button(action: { onRetake(); dismiss() }) {
                        Label(
                            String(localized: "preview.retake",
                                   defaultValue: "重拍",
                                   bundle: .main),
                            systemImage: "arrow.counterclockwise"
                        )
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .background(.white.opacity(0.12), in: Capsule())
                        .foregroundStyle(OverlayTokens.warmWhite)
                    }
                    Button(action: { onSave(); dismiss() }) {
                        Label(
                            String(localized: "preview.save",
                                   defaultValue: "保存",
                                   bundle: .main),
                            systemImage: "square.and.arrow.down"
                        )
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .background(OverlayTokens.gold.opacity(0.85), in: Capsule())
                        .foregroundStyle(OverlayTokens.bg)
                    }
                }
                .padding(.bottom, 24)
            }
        }
    }
}
