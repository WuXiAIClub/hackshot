import SwiftUI

/// zoom-arc-trigger-v2 §3 — 跨 view activate + drag-forwarding 通道。
///
/// CameraView 的 zoom 药丸 chip 是常驻可见的；tap 它 → `activate()` 让 ZoomArc 入场；
/// 在 chip 上直接按住拖动（无感衔接）→ 把 DragGesture.Value 通过 `publishPan` 转发给
/// ZoomArc，由 ZoomArc 内部用同一套 `processDragValue` 把横向位移映射成 zoom 增量。
///
/// - `activateRequest` 用 UUID 而非 Bool：避免"已经 active 时再 tap 一次"被 SwiftUI
///   去重忽略。
/// - `forwardPan` 用 optional：onChanged → 非 nil；onEnded → nil，让 ZoomArc 同步
///   `.onChange` 收到 reset 信号、清掉拖拽起点。
@MainActor
final class ZoomArcCoordinator: ObservableObject {
    @Published var activateRequest: UUID = UUID()
    @Published var forwardPan: DragGesture.Value? = nil

    func activate() { activateRequest = UUID() }

    func publishPan(_ value: DragGesture.Value) { forwardPan = value }
    func endPan() { forwardPan = nil }
}
