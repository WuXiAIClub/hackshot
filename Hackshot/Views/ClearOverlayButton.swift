import SwiftUI
import OverlayKit

/// Issue #13 — 构图叠加清除按钮（X）。
///
/// Product 视觉规范 (note 6069)：
/// - 视觉直径 36pt 圆，命中区 44×44pt（外扩透明 padding，符合 HIG）
/// - 底色 `Color.black.opacity(0.55)`，无边框
/// - 阴影 `shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2)`
/// - 图标 SF Symbol `xmark`，weight `.semibold`，size 14pt，白色
/// - tap 行为完全由调用方注入（haptic + clearAll），本 view 不持状态
///
/// a11y：label / hint 走 String Catalog（`overlay.clear.label` / `overlay.clear.hint`）。
struct ClearOverlayButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                // 视觉圆 36pt
                Circle()
                    .fill(Color.black.opacity(0.55))
                    .frame(width: 36, height: 36)
                    .shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2)
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
            // 命中区 44×44pt（外扩透明 padding）
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("overlay.clear.label"))
        .accessibilityHint(Text("overlay.clear.hint"))
    }
}

#Preview {
    ZStack {
        OverlayTokens.bg
        ClearOverlayButton(action: {})
    }
}
