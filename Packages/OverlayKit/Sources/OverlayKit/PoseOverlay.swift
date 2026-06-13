import SwiftUI
import Catalog

/// Pose illustration layer.
///
/// 在 Guide 之上再叠一层 `_pose.png`（或英文环境的 `_pose_en.png`）。
/// 支持显式 path 覆盖：multi-variant（如 fibonacci）调用方按 variant id 选好 path
/// 通过 `overridePath` 传入。
///
/// 横屏处理同 GuideOverlay：fit + 反向旋转（Issue #1 / Bug 2）。
///
/// Behavior reference (from the original prototype):
/// ```dart
/// if (_selectedPosePath != null)
///   Positioned(... child: Opacity(opacity: _poseOpacity,
///     child: Image.asset(_selectedPosePath!, fit: BoxFit.contain)))
/// ```
public struct PoseOverlay: View {
    let composition: Composition
    let opacity: Double
    let visible: Bool
    let english: Bool
    /// 显式 path 覆盖（用于 multi-variant 选中某个 variant 的 pose）。
    /// 例如 `"compositions/fibonacci_pose_standing.png"`。
    let overridePath: String?
    let orientation: PhysicalOrientation
    let bundle: Bundle

    public init(composition: Composition,
                opacity: Double,
                visible: Bool,
                english: Bool = false,
                overridePath: String? = nil,
                orientation: PhysicalOrientation = .portrait,
                bundle: Bundle = .main) {
        self.composition = composition
        self.opacity = opacity
        self.visible = visible
        self.english = english
        self.overridePath = overridePath
        self.orientation = orientation
        self.bundle = bundle
    }

    public var body: some View {
        if visible, let img = resolvedImage() {
            Group {
                if orientation.isLandscape {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .rotationEffect(orientation.textRotation)
                } else {
                    // build 1054 fix(overlay-big-circle): 跟 GuideOverlay 一起从 fill 改 fit。
                    // pose PNG 同样是 2:3 标注资源，在高长屏上 fill 会套同样的「中央大圆」问题。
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

    private func resolvedImage() -> UIImage? {
        if let p = overridePath {
            return CompositionResourceLoader.image(relativePath: p, bundle: bundle)
        }
        return CompositionResourceLoader.poseImage(for: composition, english: english, bundle: bundle)
    }
}
