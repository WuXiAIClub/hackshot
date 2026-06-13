import UIKit
@preconcurrency import AVFoundation

/// UIView 子类，layer = `AVCaptureVideoPreviewLayer`。
///
/// 配合 `CameraPreview` (UIViewRepresentable) 嵌入 SwiftUI。
/// 提供归一化坐标 ↔ device point 的转换 helper（点击对焦用）。
public final class CameraPreviewView: UIView {
    public override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    public var previewLayer: AVCaptureVideoPreviewLayer {
        // swiftlint:disable:next force_cast
        layer as! AVCaptureVideoPreviewLayer
    }

    public func attach(session: AVCaptureSession) {
        previewLayer.session = session
        previewLayer.videoGravity = .resizeAspectFill
        // 竖屏锁（Info.plist 已限制，仅做兜底）
        if let conn = previewLayer.connection,
           conn.isVideoOrientationSupported {
            conn.videoOrientation = .portrait
        }
    }

    /// 把视图坐标（pt，相对本 view）转为相机设备归一化坐标（用于 focusPointOfInterest）。
    /// 必须在视图布局完成后调用。
    public func deviceNormalizedPoint(from layerPoint: CGPoint) -> CGPoint {
        previewLayer.captureDevicePointConverted(fromLayerPoint: layerPoint)
    }
}
