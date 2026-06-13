import UIKit

/// CAShapeLayer 画姿势骨架的渲染器。
///
/// **MVP 完全为 stub**：所有方法 no-op。v1.1 才接 Vision joints 输出。
/// 保留类型与公开签名，避免 v1.1 引入时上游需要改 UI 接线。
public final class PoseOverlayRenderer {

    public weak var hostLayer: CALayer?

    public init() {}

    /// 接收最新 pose 观测并刷新骨架。MVP no-op。
    public func render(_ observations: [PoseObservation]) {
        // TODO(v1.1)
    }

    public func clear() {
        // TODO(v1.1)
    }
}
