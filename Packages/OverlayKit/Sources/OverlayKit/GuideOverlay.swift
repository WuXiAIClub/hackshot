import SwiftUI
import Catalog

/// 构图线稿 PNG 叠加层（F-08）。Flutter 默认透明度 0.6。
///
/// 行为：
/// - 从 bundle 加载 `composition.guide` 指向的 PNG
/// - 竖屏 `.scaledToFit()` 保留构图标注原始比例（Bug fix build 1054）：
///   guide PNG 是 1024×1536 (2:3) 的标注图，iPhone 预览帧通常更细更高 (~9:19.5)。
///   旧实现用 `.scaledToFill()` 把 2:3 图按高度撑满后，宽度溢出 ~40%，导致 PNG 中央的圆环/
///   标注被同比放大到屏幕宽度的 1.4 倍，再被 clipped 切边——视觉表现就是「画面中央罩了一个
///   大圆形蒙版」。改用 `.scaledToFit()` 后，PNG 按短边贴合，标注尺寸保持作者设计意图，
///   上下若有剩余空间则透明留白（不影响相机预览，preview 在底层独立呈现）。
/// - 横屏 `.scaledToFit()` + 反向旋转，避免标注文字飞出屏幕（Issue #1 / Bug 2）
/// - `allowsHitTesting(false)`：不挡相机手势
public struct GuideOverlay: View {
    let composition: Composition
    let opacity: Double
    let visible: Bool
    let english: Bool
    let orientation: PhysicalOrientation
    let bundle: Bundle

    public init(composition: Composition,
                opacity: Double,
                visible: Bool,
                english: Bool = false,
                orientation: PhysicalOrientation = .portrait,
                bundle: Bundle = .main) {
        self.composition = composition
        self.opacity = opacity
        self.visible = visible
        self.english = english
        self.orientation = orientation
        self.bundle = bundle
    }

    public var body: some View {
        if visible, let img = CompositionResourceLoader.guideImage(for: composition, english: english, bundle: bundle) {
            Group {
                if orientation.isLandscape {
                    // 横屏：fit 防止裁切（标注文字保留在画内）+ 反向旋转匹配手持方向
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .rotationEffect(orientation.textRotation)
                } else {
                    // build 1054 fix(overlay-big-circle): 竖屏 fit 而非 fill。
                    // 旧 fill 把 2:3 guide PNG 放大到屏宽 1.4×，中央圆形标注变成「大圆蒙版」。
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                }
            }
            .opacity(opacity)
            .allowsHitTesting(false)
            .clipped()
            .animation(.easeInOut(duration: 0.3), value: orientation)
        }
    }
}
