import SwiftUI
import Catalog

/// 实拍参考 JPG 叠加层（F-09）。Flutter 默认透明度 0.3。
/// 横屏：fit + 反向旋转（Issue #1 / Bug 2）。
public struct PhotoOverlay: View {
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
        if visible, let img = CompositionResourceLoader.photoImage(for: composition, english: english, bundle: bundle) {
            Group {
                if orientation.isLandscape {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .rotationEffect(orientation.textRotation)
                } else {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                }
            }
            .opacity(opacity)
            .allowsHitTesting(false)
            .clipped()
            .animation(.easeInOut(duration: 0.3), value: orientation)
        }
    }
}
