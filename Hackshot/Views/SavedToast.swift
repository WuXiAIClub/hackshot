import SwiftUI
import OverlayKit

/// "已保存" Toast，1s 自动消失（由 VM 控制 visible）。
struct SavedToast: View {
    var body: some View {
        Text("save.succeeded")
            .font(.subheadline.weight(.light))
            .tracking(1.5)
            .foregroundStyle(OverlayTokens.warmWhite)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(OverlayTokens.bg.opacity(0.9), in: RoundedRectangle(cornerRadius: 8))
    }
}
