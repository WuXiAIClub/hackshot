import Foundation
import CoreGraphics

/// Vision body pose 检测的极简封装。
///
/// **MVP 范围内只占位**，不实际调用 Vision；v1.1 才填实（SDD T-51, Phase 5）。
/// 留住公开类型，让上游 UI 层在 v1.1 切实现时不用改类型签名。
public struct PoseDetector: Sendable {

    public init() {}

    /// 占位检测。MVP 一直返回空数组。
    public func detect(/* image */) async -> [PoseObservation] {
        // TODO(v1.1): VNDetectHumanBodyPoseRequest
        []
    }
}

public struct PoseObservation: Sendable, Hashable {
    public let joints: [CGPoint]
    public init(joints: [CGPoint]) { self.joints = joints }
}
