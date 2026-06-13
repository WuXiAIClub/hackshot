import SwiftUI
import OverlayKit

/// Tap-to-focus 的视觉反馈：黄色方框，出现 → 0.5s 后淡出。
///
/// 使用：在 SwiftUI 树里 `.position()` 到 tap 点，并配合 `.id(point)`
/// 让每次新 tap 触发重新 appear 动画。
struct FocusReticle: View {
    @State private var scale: CGFloat = 1.4
    @State private var opacity: Double = 0.0

    var body: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .stroke(OverlayTokens.gold, lineWidth: 1.5)
            .frame(width: 72, height: 72)
            .scaleEffect(scale)
            .opacity(opacity)
            .onAppear {
                // 出现：80ms 缩到 1.0、不透明度上到 1
                withAnimation(.easeOut(duration: 0.12)) {
                    scale = 1.0
                    opacity = 1.0
                }
                // 0.5s 后淡出（200ms）
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    withAnimation(.easeIn(duration: 0.2)) {
                        opacity = 0.0
                    }
                }
            }
    }
}
