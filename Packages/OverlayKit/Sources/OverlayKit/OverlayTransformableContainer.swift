import SwiftUI
import UIKit

// MARK: - OverlayTransform

/// `OverlayTransform` 描述蒙版（Photo + Guide + Pose 三层共同）的当前 scale + translation。
///
/// 设计原则：
/// - **不存** rotation / shear，只 scale + translate。简单矩阵叠加，避免漂移。
/// - 单位：scale 无单位；translation 单位 pt（相对预览区中心）。
/// - identity = `OverlayTransform(scale: 1, translation: .zero)`。
public struct OverlayTransform: Equatable, Sendable {
    public var scale: CGFloat
    public var translation: CGSize

    public static let identity = OverlayTransform(scale: 1.0, translation: .zero)

    public init(scale: CGFloat = 1.0, translation: CGSize = .zero) {
        self.scale = scale
        self.translation = translation
    }
}

// MARK: - Tunables

/// 缩放范围（PM 决策：0.5x ~ 3.0x，参考 Issue #4 / #5）。
public enum OverlayTransformConfig {
    public static let minScale: CGFloat = 0.5
    public static let maxScale: CGFloat = 3.0
    /// 1.0x 吸附阈值（落在 ±snapZone 内 → snap to 1.0）。
    public static let snapZone: CGFloat = 0.05
    /// 拖动边界：内容外接框至少保留这么多 pt 与屏幕对齐线可见。
    public static let edgeKeepInScreen: CGFloat = 24.0
    /// 橡皮筋阻尼系数（越小越紧，松手回弹越快）。
    public static let rubberBandResistance: CGFloat = 0.55
    /// 双击 / 松手回弹动画时长。
    public static let resetAnimationDuration: Double = 0.25
}

// MARK: - OverlayTransformableContainer
//
// 把 Photo / Guide / Pose 三层包成一个共享 transform 的容器。
//
// 关键设计：
// - 内容（ZStack 子树）只是被动渲染，通过 `.scaleEffect` + `.offset` 跟随 transform。
// - 手势在 **CameraPreviewView 那一层** 识别（见 CameraPreview.installOverlayGestures），
//   不在本容器内挂 UIViewRepresentable。原因：
//   1. 容器需要 allowsHitTesting(false) 让 tap-to-focus 单指事件穿透到相机预览。
//   2. 把全部手势集中到 CameraPreviewView 一个识别链，方便用 `require(toFail:)`
//      把 single-tap focus 推迟到 double-tap reset 失败之后（仅当 overlay 可见时）。
//
// 因此本容器**纯 SwiftUI**，只是一个 view modifier 风格的 wrapper。
public struct OverlayTransformableContainer<Content: View>: View {
    let transform: OverlayTransform
    @ViewBuilder let content: () -> Content

    public init(transform: OverlayTransform,
                @ViewBuilder content: @escaping () -> Content) {
        self.transform = transform
        self.content = content
    }

    public var body: some View {
        content()
            // 顺序：scale 先（围绕中心），再 offset，等价于 CGAffineTransform(scale).concat(translate)。
            .scaleEffect(transform.scale, anchor: .center)
            .offset(x: transform.translation.width, y: transform.translation.height)
            // 内层 Image 已 allowsHitTesting(false)；这里再保险一道，
            // 任何 SwiftUI 输入都不被该层吞掉（所有手势走 CameraPreviewView）。
            .allowsHitTesting(false)
            .animation(nil, value: transform) // 实时跟手；动画由调用方在 reset 时 withAnimation 包
    }
}

// MARK: - Math helpers (made internal so CameraView / hosting layer can reuse)

public enum OverlayTransformMath {

    /// 把候选 scale 做范围限制 + 1.0x 吸附 + 橡皮筋阻尼。
    /// - parameter raw: 当前手势刚算出的 scale（可能越界）。
    /// - parameter live: true = 手势进行中（越界用橡皮筋阻尼），false = 松手（直接 clamp）。
    public static func sanitizeScale(_ raw: CGFloat, live: Bool) -> CGFloat {
        let lo = OverlayTransformConfig.minScale
        let hi = OverlayTransformConfig.maxScale

        // 1.0x 吸附
        if abs(raw - 1.0) < OverlayTransformConfig.snapZone {
            return 1.0
        }

        if raw >= lo && raw <= hi { return raw }

        if !live {
            return min(max(raw, lo), hi)
        }
        // 越界橡皮筋
        let resist = OverlayTransformConfig.rubberBandResistance
        if raw < lo {
            let delta = lo - raw
            return lo - delta * resist
        } else {
            let delta = raw - hi
            return hi + delta * resist
        }
    }

    /// 拖动边界 clamp / 橡皮筋。
    /// - parameter raw: 当前候选 translation。
    /// - parameter viewSize: 预览区可视尺寸（pt）。
    /// - parameter scale: 当前 overlay scale（用来估算"内容外接框"）。
    /// - parameter live: true = 手势进行中（橡皮筋），false = 松手（硬 clamp）。
    public static func sanitizeTranslation(_ raw: CGSize,
                                           viewSize: CGSize,
                                           scale: CGFloat,
                                           live: Bool) -> CGSize {
        // 估算"内容外接框"：overlay 以 fit 形式铺满预览区，scale 后宽高 ≈ viewSize * scale。
        // 边界规则：内容必须至少有 `edgeKeepInScreen` pt 在屏内可见。
        // → 允许 translation 范围 ≈ ±(scaledHalf - keep + viewHalf 之差)。这里走简化模型：
        //   允许的最大平移 = (scaledHalf + viewHalf) - keep    （内容边缘距对侧屏边 keep pt）。
        // 当 scale<1 时内容比预览小，maxOffset 会变成负数 → clamp 到 0（不准移）。
        let keep = OverlayTransformConfig.edgeKeepInScreen
        let halfW = viewSize.width  * 0.5
        let halfH = viewSize.height * 0.5
        let scaledHalfW = halfW * scale
        let scaledHalfH = halfH * scale

        let maxX = max(0, scaledHalfW + halfW - keep - viewSize.width) // = max(0, scaledHalfW - halfW - keep + halfW) 简化后
        // 推导：内容右边缘到屏幕左边的距离 = halfW + translation.x + scaledHalfW；
        // 要求 ≥ keep ⇒ translation.x ≥ keep - halfW - scaledHalfW（典型为负，下限）。
        // 同时内容左边缘到屏幕右边距离 = halfW - translation.x + scaledHalfW ≥ keep
        // ⇒ translation.x ≤ halfW + scaledHalfW - keep。
        // 取对称 ⇒ |tx| ≤ scaledHalfW + halfW - keep —— 但这只允许大幅平移，跟"保留 24pt"语义不符。
        //
        // 实际想要的语义：内容矩形与预览矩形必须保留 ≥ keep pt 的相交。
        // 即 |tx| ≤ scaledHalfW + halfW - keep，但 scale 小于 1 时 (scaledHalfW + halfW) 仍 > keep，
        // 会允许把小内容拖到几乎全部出屏 —— 这不是用户想要的。
        // 用户语义其实是：**内容外接框至少 keep pt 留在屏幕内** ⇒
        //   |tx| ≤ scaledHalfW + halfW - keep   （当 scaledHalfW < halfW 时，这等于 halfW + scaledHalfW - keep，
        //    实际可拖范围 = halfW + scaledHalfW - keep，会让小内容能拖到一边只露 keep pt — 合理）。
        // OK，这就是公式。
        _ = maxX // 上面那行只是中间变量留作思考记录
        let limitX = max(0, scaledHalfW + halfW - keep)
        let limitY = max(0, scaledHalfH + halfH - keep)

        func axis(_ v: CGFloat, limit: CGFloat) -> CGFloat {
            if abs(v) <= limit { return v }
            if !live { return v.sign == .minus ? -limit : limit }
            let over = abs(v) - limit
            let damped = limit + over * OverlayTransformConfig.rubberBandResistance
            return v.sign == .minus ? -damped : damped
        }

        return CGSize(width: axis(raw.width, limit: limitX),
                      height: axis(raw.height, limit: limitY))
    }
}
