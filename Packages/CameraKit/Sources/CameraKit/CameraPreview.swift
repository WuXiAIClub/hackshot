import SwiftUI
@preconcurrency import AVFoundation
import UIKit

/// SwiftUI 包壳，挂载 `AVCaptureVideoPreviewLayer`。
///
/// 用法（最小）：
/// ```
/// CameraPreview(session: controller.session)
///     .onPreviewTap { devicePoint, viewPoint in
///         controller.focus(atDevicePoint: devicePoint)
///         vm.showFocusIndicator(at: viewPoint)
///     }
/// ```
///
/// Usage (Issue #4 / #5 — overlay gestures):
/// 通过 `installOverlayGestures` 注册 pinch / 双指 pan / 双击三套手势。
/// 所有手势都挂在 CameraPreviewView 自己身上（与 tap-to-focus 共用一个识别链），
/// 当 `enabled=false`（无构图）时全部 `isEnabled=false`，仅保留 tap-to-focus。
/// 当 `enabled=true` 时 single-tap 会 `require(toFail:)` double-tap，存在 ~250ms 延迟。
public struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    var onDeviceTap: ((CGPoint, CGPoint) -> Void)? = nil
    var overlayGestures: OverlayGestureConfig? = nil

    public init(session: AVCaptureSession,
                onDeviceTap: ((CGPoint, CGPoint) -> Void)? = nil) {
        self.session = session
        self.onDeviceTap = onDeviceTap
    }

    public func onPreviewTap(_ handler: @escaping (CGPoint, CGPoint) -> Void) -> CameraPreview {
        var copy = self
        copy.onDeviceTap = handler
        return copy
    }

    /// Issue #4 / #5: installs the overlay gesture trio (pinch / 2-finger pan / double-tap reset).
    /// - parameter enabled: 当前构图是否可见。false 时全部 disable，single-tap focus 不被 require-fail 延迟。
    public func installOverlayGestures(_ config: OverlayGestureConfig) -> CameraPreview {
        var copy = self
        copy.overlayGestures = config
        return copy
    }

    public func makeCoordinator() -> Coordinator { Coordinator(self) }

    public func makeUIView(context: Context) -> CameraPreviewView {
        let v = CameraPreviewView()
        v.attach(session: session)

        // single-tap → 对焦
        let tap = UITapGestureRecognizer(target: context.coordinator,
                                         action: #selector(Coordinator.handleTap(_:)))
        tap.numberOfTapsRequired = 1
        v.addGestureRecognizer(tap)
        context.coordinator.tapFocus = tap

        // Overlay 手势：pinch / 2-finger pan / double-tap
        let pinch = UIPinchGestureRecognizer(target: context.coordinator,
                                             action: #selector(Coordinator.handlePinch(_:)))
        pinch.delegate = context.coordinator
        // Issue #12 — 明确不拦截 touch 传递，避免同层 SwiftUI 手势被认定为取消。
        pinch.cancelsTouchesInView = false
        v.addGestureRecognizer(pinch)
        context.coordinator.pinch = pinch

        let pan = UIPanGestureRecognizer(target: context.coordinator,
                                         action: #selector(Coordinator.handlePan(_:)))
        pan.minimumNumberOfTouches = 2
        pan.maximumNumberOfTouches = 2
        pan.delegate = context.coordinator
        // Issue #12 — 同上：双指 pan 与 pinch 同时识别，不吃 touch。
        pan.cancelsTouchesInView = false
        v.addGestureRecognizer(pan)
        context.coordinator.pan = pan

        let doubleTap = UITapGestureRecognizer(target: context.coordinator,
                                               action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        v.addGestureRecognizer(doubleTap)
        context.coordinator.doubleTap = doubleTap

        // single-tap 等 double-tap 失败后再触发（仅当 overlay 可用时实际延迟，否则 double-tap disabled，
        // require-fail 立即满足，无感知延迟）。
        tap.require(toFail: doubleTap)

        // Issue #11: 0.5s long-press enters "overlay-adjust mode". Enabled only when overlayGestures.enabled.
        let longPress = UILongPressGestureRecognizer(target: context.coordinator,
                                                     action: #selector(Coordinator.handleLongPress(_:)))
        longPress.minimumPressDuration = 0.5
        longPress.numberOfTouchesRequired = 1
        longPress.delegate = context.coordinator
        v.addGestureRecognizer(longPress)
        context.coordinator.longPress = longPress
        // 长按胜出后 single-tap-focus 不应再触发（用户意图是进入编辑态，不是对焦）。
        tap.require(toFail: longPress)

        context.coordinator.view = v
        return v
    }

    public func updateUIView(_ uiView: CameraPreviewView, context: Context) {
        context.coordinator.parent = self
        // 更新 overlay 手势开关
        let on = (overlayGestures?.enabled ?? false)
        // Issue #11: pinch now has dual duty (default = camera zoom; overlay-adjust mode = overlay scale).
        // 没有构图时 camera zoom 仍应可用——所以 pinch 总是启用（只要 cameraZoomEnabled 或 overlay enabled）。
        let pinchOn = on || (overlayGestures?.cameraZoomEnabled ?? false)
        context.coordinator.pinch?.isEnabled = pinchOn
        context.coordinator.pan?.isEnabled = on
        context.coordinator.doubleTap?.isEnabled = on
        // long-press 仅在有 overlay 可调时才有意义
        context.coordinator.longPress?.isEnabled = on
    }

    public final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: CameraPreview
        weak var view: CameraPreviewView?

        var tapFocus: UITapGestureRecognizer?
        var pinch: UIPinchGestureRecognizer?
        var pan: UIPanGestureRecognizer?
        var doubleTap: UITapGestureRecognizer?
        var longPress: UILongPressGestureRecognizer?

        /// pinch 起手时锁定的 base scale，用于增量计算。
        private var pinchBaseScale: CGFloat = 1.0
        /// pinch 起手时锁定的 base **camera** zoom（用于 .cameraZoom 模式增量）。
        private var pinchBaseCameraZoom: CGFloat = 1.0
        /// pinch 起手时锁定的模式（避免手势进行中模式切换造成跳变）。
        private var pinchActiveMode: OverlayAdjustMode = .cameraZoom
        /// pan 起手时锁定的 base translation。
        private var panBaseTranslation: CGSize = .zero

        init(_ parent: CameraPreview) { self.parent = parent }

        // MARK: tap-to-focus
        @objc func handleTap(_ gr: UITapGestureRecognizer) {
            guard let v = view, let handler = parent.onDeviceTap else { return }
            let layerPoint = gr.location(in: v)
            let devicePoint = v.deviceNormalizedPoint(from: layerPoint)
            handler(devicePoint, layerPoint)
        }

        // MARK: overlay gestures
        @objc func handlePinch(_ gr: UIPinchGestureRecognizer) {
            guard let cb = parent.overlayGestures else { return }
            switch gr.state {
            case .began:
                // 锁定模式 + 双 base，避免中途切模式造成跳变。
                pinchActiveMode = cb.mode()
                pinchBaseScale = cb.currentScale()
                pinchBaseCameraZoom = cb.currentCameraZoom()
                if pinchActiveMode == .cameraZoom {
                    cb.onCameraZoomBegan()
                }
            case .changed:
                if pinchActiveMode == .cameraZoom {
                    let candidate = pinchBaseCameraZoom * gr.scale
                    cb.onCameraZoomChanged(candidate)
                } else {
                    let candidate = pinchBaseScale * gr.scale
                    cb.onScaleChanged(candidate)
                }
            case .ended, .cancelled, .failed:
                if pinchActiveMode == .cameraZoom {
                    cb.onCameraZoomEnded()
                } else {
                    cb.onScaleEnded()
                }
            default: break
            }
        }

        @objc func handleLongPress(_ gr: UILongPressGestureRecognizer) {
            guard gr.state == .began, let cb = parent.overlayGestures else { return }
            cb.onLongPressEnterOverlayEdit()
        }

        @objc func handlePan(_ gr: UIPanGestureRecognizer) {
            guard let cb = parent.overlayGestures, let v = view else { return }
            // Issue #11: 2-finger pan only drags the overlay in .overlay mode;
            // .cameraZoom 模式下 2-指 pan 不做事（避免“pinch 变 zoom但 pan 还在拖蒙版”的脱节感）。
            guard cb.mode() == .overlay else { return }
            switch gr.state {
            case .began:
                panBaseTranslation = cb.currentTranslation()
            case .changed:
                let t = gr.translation(in: v)
                let candidate = CGSize(width: panBaseTranslation.width + t.x,
                                       height: panBaseTranslation.height + t.y)
                cb.onTranslationChanged(candidate)
            case .ended, .cancelled, .failed:
                cb.onTranslationEnded()
            default: break
            }
        }

        @objc func handleDoubleTap(_ gr: UITapGestureRecognizer) {
            guard gr.state == .ended else { return }
            parent.overlayGestures?.onDoubleTapReset()
        }

        // MARK: UIGestureRecognizerDelegate — pinch & pan 同时识别（#5 要求）
        public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                                      shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            let set: [UIGestureRecognizer?] = [pinch, pan]
            return set.contains(where: { $0 === gestureRecognizer }) &&
                   set.contains(where: { $0 === other })
        }
    }
}

// MARK: - OverlayGestureConfig

/// Issue #11: pinch dual-duty mode.
/// - `.cameraZoom`（默认）：双指 pinch → 相机 zoom（iOS 原生行为）
/// - `.overlay`：双指 pinch → overlay scale（构图蒙版缩放）
public enum OverlayAdjustMode: Sendable {
    case cameraZoom
    case overlay
}

/// Issue #4 / #5 / #11: callback set for overlay + camera-zoom gestures.
///
/// CameraPreview 不知道 overlay 当前 transform / camera zoom 是多少（那是 VM 的事），
/// 通过 `currentScale` / `currentTranslation` / `currentCameraZoom` 闭包回查；
/// 通过 `on*Changed/Ended` 闭包回写。
public struct OverlayGestureConfig {
    public let enabled: Bool
    /// camera zoom 是否允许 pinch 控制（一般始终 true，只有前摄无 zoom 范围时为 false）。
    public let cameraZoomEnabled: Bool
    /// 当前手势分派模式（lambda，每次 pinch began 时查一次并锁定）。
    public let mode: () -> OverlayAdjustMode
    public let currentScale: () -> CGFloat
    public let currentTranslation: () -> CGSize
    public let currentCameraZoom: () -> CGFloat
    public let onScaleChanged: (CGFloat) -> Void
    public let onScaleEnded: () -> Void
    public let onTranslationChanged: (CGSize) -> Void
    public let onTranslationEnded: () -> Void
    public let onDoubleTapReset: () -> Void
    public let onCameraZoomBegan: () -> Void
    public let onCameraZoomChanged: (CGFloat) -> Void
    public let onCameraZoomEnded: () -> Void
    public let onLongPressEnterOverlayEdit: () -> Void

    public init(enabled: Bool,
                cameraZoomEnabled: Bool = true,
                mode: @escaping () -> OverlayAdjustMode = { .cameraZoom },
                currentScale: @escaping () -> CGFloat,
                currentTranslation: @escaping () -> CGSize,
                currentCameraZoom: @escaping () -> CGFloat = { 1.0 },
                onScaleChanged: @escaping (CGFloat) -> Void,
                onScaleEnded: @escaping () -> Void,
                onTranslationChanged: @escaping (CGSize) -> Void,
                onTranslationEnded: @escaping () -> Void,
                onDoubleTapReset: @escaping () -> Void,
                onCameraZoomBegan: @escaping () -> Void = {},
                onCameraZoomChanged: @escaping (CGFloat) -> Void = { _ in },
                onCameraZoomEnded: @escaping () -> Void = {},
                onLongPressEnterOverlayEdit: @escaping () -> Void = {}) {
        self.enabled = enabled
        self.cameraZoomEnabled = cameraZoomEnabled
        self.mode = mode
        self.currentScale = currentScale
        self.currentTranslation = currentTranslation
        self.currentCameraZoom = currentCameraZoom
        self.onScaleChanged = onScaleChanged
        self.onScaleEnded = onScaleEnded
        self.onTranslationChanged = onTranslationChanged
        self.onTranslationEnded = onTranslationEnded
        self.onDoubleTapReset = onDoubleTapReset
        self.onCameraZoomBegan = onCameraZoomBegan
        self.onCameraZoomChanged = onCameraZoomChanged
        self.onCameraZoomEnded = onCameraZoomEnded
        self.onLongPressEnterOverlayEdit = onLongPressEnterOverlayEdit
    }
}
