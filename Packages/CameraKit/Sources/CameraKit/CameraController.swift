@preconcurrency import AVFoundation
import Foundation
@preconcurrency import Photos
import UIKit

// MARK: - Public types

// MARK: - Flash mode removed
// `CameraFlashMode` was removed in Issue #4 (camera-bar-cleanup).
// 闪光灯按钮使用率极低，占顶栏空间。`AVCapturePhotoSettings.flashMode` 现在固定 .off。
// 如未来要恢复，按 git blame 此处即可找回原实现。

public enum CameraPosition: Sendable {
    case back, front

    public var av: AVCaptureDevice.Position {
        self == .back ? .back : .front
    }
}

public enum CameraError: Error, CustomStringConvertible, Sendable {
    case permissionDenied
    case noDeviceFound(CameraPosition)
    case cannotAddInput
    case cannotAddOutput
    case captureFailed(underlying: Error?)
    case notReady

    public var description: String {
        switch self {
        case .permissionDenied:           return "Camera permission denied"
        case .noDeviceFound(let p):       return "No camera device for \(p)"
        case .cannotAddInput:             return "Cannot add capture input"
        case .cannotAddOutput:            return "Cannot add capture output"
        case .captureFailed(let e):       return "Photo capture failed: \(e?.localizedDescription ?? "unknown")"
        case .notReady:                   return "Camera not ready"
        }
    }
}

// MARK: - CameraController
//
// AVCaptureSession 封装。覆盖 SDD §4 Phase 2: T-20..T-26（除 T-27 zoom indicator 是 UI 层）。
// 设计原则：
// - 所有 session 配置改动在 sessionQueue 后台串行，避免主线程卡顿
// - @Published 状态在主线程更新（@MainActor 包外 wrap）
// - 权限请求异步，UI 层等 isReady 后再渲染
//
@MainActor
public final class CameraController: NSObject, ObservableObject {

    // MARK: Published state

    @Published public private(set) var isReady: Bool = false
    @Published public private(set) var hasPermission: Bool = false
    @Published public private(set) var currentZoom: CGFloat = 1.0
    @Published public private(set) var minZoom: CGFloat = 1.0
    /// 实际可用 max，做了 5× 的软上限（Flutter 版未限，超过后画质崩；SDD §3.2 备注）。
    @Published public private(set) var maxZoom: CGFloat = 5.0
    @Published public private(set) var position: CameraPosition = .back
    /// Issue #11 — current activeFormat horizontal FOV (degrees). Nil = unavailable (fallback path).
    /// 切换镜头 / 切 format 时由 controller 主动刷新。
    @Published public private(set) var horizontalFieldOfView: Float? = nil

    // MARK: Session

    public nonisolated let session = AVCaptureSession()
    private nonisolated let sessionQueue = DispatchQueue(label: "com.miaoshot.hack.camera.session")
    // 以下 AV 对象的读写都在 sessionQueue 串行进行（原有设计），
    // 为了从该 queue 内的 @Sendable closure 访问，标为 nonisolated(unsafe)。
    private nonisolated(unsafe) var videoInput: AVCaptureDeviceInput?
    private nonisolated(unsafe) var photoOutput = AVCapturePhotoOutput()

    /// 当前生效的 device（用于 zoom/focus）。只在 sessionQueue 上读写。
    private nonisolated var currentDevice: AVCaptureDevice? { videoInput?.device }

    // 拍照异步桥
    private var captureContinuation: CheckedContinuation<Data, Error>?

    public override init() {
        super.init()
    }

    // MARK: Permissions

    /// 请求相机权限。返回 true = 已授权。
    @discardableResult
    public func requestPermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            hasPermission = true
            return true
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            hasPermission = granted
            return granted
        case .denied, .restricted:
            hasPermission = false
            return false
        @unknown default:
            hasPermission = false
            return false
        }
    }

    /// 请求相册写入权限（用于保存照片）。返回是否可保存。
    @discardableResult
    public func requestPhotoAddPermission() async -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        switch status {
        case .authorized, .limited:
            return true
        case .notDetermined:
            return await withCheckedContinuation { cont in
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { s in
                    cont.resume(returning: s == .authorized || s == .limited)
                }
            }
        default:
            return false
        }
    }

    // MARK: Lifecycle

    /// 配置 session + 启动。权限会先请求。
    public func configure() async throws {
        guard await requestPermission() else {
            throw CameraError.permissionDenied
        }

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            sessionQueue.async { [weak self] in
                guard let self else { cont.resume(); return }
                do {
                    self.session.beginConfiguration()
                    self.session.sessionPreset = .photo
                    try self.attachInput(position: .back)
                    try self.attachPhotoOutput()
                    self.session.commitConfiguration()
                    self.session.startRunning()
                    cont.resume()
                } catch {
                    self.session.commitConfiguration()
                    cont.resume(throwing: error)
                }
            }
        }

        // 主线程更新 ready/zoom 范围
        let dev = currentDevice
        self.minZoom = dev?.minAvailableVideoZoomFactor ?? 1.0
        let hardMax = dev?.maxAvailableVideoZoomFactor ?? 5.0
        self.maxZoom = min(hardMax, 5.0)
        self.currentZoom = 1.0
        self.horizontalFieldOfView = Self.readFOV(dev)
        self.isReady = true
    }

    /// 应用退后台/前台时调用。
    public func stop() {
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    public func resume() {
        sessionQueue.async { [session] in
            if !session.isRunning { session.startRunning() }
        }
    }

    // MARK: Input wiring

    private nonisolated func attachInput(position: CameraPosition) throws {
        guard let device = Self.discoverDevice(position: position.av) else {
            throw CameraError.noDeviceFound(position)
        }
        let input = try AVCaptureDeviceInput(device: device)

        // ⚠️ `canAddInput` returns false while another video input is still attached
        // (a session can only carry one video input). When switching front<->back we must
        // remove the existing input FIRST, then probe `canAddInput`. The previous order
        // caused `switchCamera()` to always throw `.cannotAddInput` after the first flip,
        // which surfaced to the user as "相机翻转报错不能用" once we stopped swallowing the
        // error with `try?` in CameraView. See user bug report (build 1007).
        let previous = videoInput
        if let existing = previous { session.removeInput(existing) }
        guard session.canAddInput(input) else {
            // restore the previous input so the session remains usable
            if let existing = previous, session.canAddInput(existing) {
                session.addInput(existing)
            }
            throw CameraError.cannotAddInput
        }
        session.addInput(input)
        videoInput = input

        // After switching cameras, the photo output's video connection needs its
        // orientation/mirroring re-applied — otherwise the front camera comes back
        // with the wrong mirror state or rotated output on some devices.
        if let connection = photoOutput.connection(with: .video) {
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = (position == .front)
            }
        }
    }

    private nonisolated func attachPhotoOutput() throws {
        guard session.canAddOutput(photoOutput) else {
            throw CameraError.cannotAddOutput
        }
        if !session.outputs.contains(photoOutput) {
            session.addOutput(photoOutput)
        }
        photoOutput.maxPhotoQualityPrioritization = .balanced
    }

    private nonisolated static func discoverDevice(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [
                .builtInWideAngleCamera,
                .builtInDualCamera,
                .builtInTripleCamera
            ],
            mediaType: .video,
            position: position
        )
        return discovery.devices.first
    }

    // MARK: Camera switching (T-25)

    public func switchCamera() async throws {
        let target: CameraPosition = (position == .back) ? .front : .back
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            sessionQueue.async { [weak self] in
                guard let self else { cont.resume(); return }
                self.session.beginConfiguration()
                do {
                    try self.attachInput(position: target)
                    self.session.commitConfiguration()
                    cont.resume()
                } catch {
                    self.session.commitConfiguration()
                    cont.resume(throwing: error)
                }
            }
        }
        position = target
        currentZoom = 1.0
        let dev = currentDevice
        minZoom = dev?.minAvailableVideoZoomFactor ?? 1.0
        let hardMax = dev?.maxAvailableVideoZoomFactor ?? 5.0
        maxZoom = min(hardMax, 5.0)
        horizontalFieldOfView = Self.readFOV(dev)
    }

    /// Issue #11 — read activeFormat horizontal FOV, nil-safe.
    private nonisolated static func readFOV(_ dev: AVCaptureDevice?) -> Float? {
        guard let dev else { return nil }
        let fov = dev.activeFormat.videoFieldOfView
        return fov > 0 ? fov : nil
    }

    // MARK: Zoom (T-22)

    /// 设置 zoom factor，会 clamp 到 [minZoom, maxZoom]。
    public func setZoom(_ factor: CGFloat) {
        guard let device = currentDevice else { return }
        let clamped = min(max(factor, minZoom), maxZoom)
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = clamped
                device.unlockForConfiguration()
            } catch { /* swallow */ }
        }
        currentZoom = clamped
    }

    /// Issue #4 / #9 / #10 — zoom-control path (ZoomWheel → ZoomDial → ZoomArc): smooth zoom via `ramp(toVideoZoomFactor:withRate:)`.
    /// `rate` 默认 4.0（指数倍增），接近 iOS 原生相机 chip 跳档手感。
    public func rampZoom(to factor: CGFloat, rate: Float = 4.0) {
        guard let device = currentDevice else { return }
        let clamped = min(max(factor, minZoom), maxZoom)
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                device.ramp(toVideoZoomFactor: clamped, withRate: rate)
                device.unlockForConfiguration()
            } catch { /* swallow */ }
        }
        currentZoom = clamped
    }

    /// Issue #4 — continuous-drag path: cancel any in-flight ramp and seek directly (avoids the previous ramp still running mid-drag).
    public func setZoomImmediate(_ factor: CGFloat) {
        guard let device = currentDevice else { return }
        let clamped = min(max(factor, minZoom), maxZoom)
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                device.cancelVideoZoomRamp()
                device.videoZoomFactor = clamped
                device.unlockForConfiguration()
            } catch { /* swallow */ }
        }
        currentZoom = clamped
    }

    // MARK: Focus + Exposure (T-23)
    //
    // `point` 是相机预览归一化坐标（0..1，左上原点），即 Flutter 版传入的 (x/width, y/height)。
    // AVCaptureDevice 在 portrait 下使用同样的归一化但 (0,0) 是 home 键侧——
    // 真机上需要靠 `previewLayer.captureDevicePointConverted(fromLayerPoint:)` 转换。
    // 这里给两个入口：`focus(atDevicePoint:)`（已转换）+ `focus(atNormalized:)`（直传）。
    public func focus(atDevicePoint point: CGPoint) {
        guard let device = currentDevice else { return }
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = point
                    // 一次性自动对焦到这个点（user tap），系统对完焦就锁住。
                    if device.isFocusModeSupported(.autoFocus) {
                        device.focusMode = .autoFocus
                    }
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = point
                    // 曝光跟着该区域持续调节，比 .autoExpose 的一次性更跟手。
                    if device.isExposureModeSupported(.continuousAutoExposure) {
                        device.exposureMode = .continuousAutoExposure
                    } else if device.isExposureModeSupported(.autoExpose) {
                        device.exposureMode = .autoExpose
                    }
                }
                // 用户点哪儿就以哪儿为准，不让系统拿脸框/场景识别盖掉。
                if device.isSubjectAreaChangeMonitoringEnabled == false {
                    device.isSubjectAreaChangeMonitoringEnabled = true
                }
                device.unlockForConfiguration()
            } catch { /* swallow */ }
        }
    }

    // MARK: Capture (T-26)

    /// 拍照，返回 JPEG/HEIC bytes（系统决定编码）。
    public func capturePhoto() async throws -> Data {
        guard isReady else { throw CameraError.notReady }

        let settings = AVCapturePhotoSettings()
        // Flash UI removed in Issue #4; capture is unconditionally .off.
        settings.flashMode = .off

        return try await withCheckedThrowingContinuation { cont in
            self.captureContinuation = cont
            sessionQueue.async { [weak self] in
                guard let self else { return }
                self.photoOutput.capturePhoto(with: settings, delegate: self)
            }
        }
    }

    /// 保存 photo bytes 到相册。返回是否成功。需先获 Photos add 权限。
    @discardableResult
    public func savePhotoToLibrary(_ data: Data) async throws -> Bool {
        guard await requestPhotoAddPermission() else { return false }
        return try await withCheckedThrowingContinuation { cont in
            PHPhotoLibrary.shared().performChanges {
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: data, options: nil)
            } completionHandler: { ok, err in
                if let err { cont.resume(throwing: err) }
                else { cont.resume(returning: ok) }
            }
        }
    }
}

// MARK: - AVCapturePhotoCaptureDelegate

extension CameraController: AVCapturePhotoCaptureDelegate {
    nonisolated public func photoOutput(_ output: AVCapturePhotoOutput,
                                        didFinishProcessingPhoto photo: AVCapturePhoto,
                                        error: Error?) {
        Task { @MainActor in
            let cont = self.captureContinuation
            self.captureContinuation = nil
            guard let cont else { return }
            if let error {
                cont.resume(throwing: CameraError.captureFailed(underlying: error))
                return
            }
            guard let data = photo.fileDataRepresentation() else {
                cont.resume(throwing: CameraError.captureFailed(underlying: nil))
                return
            }
            cont.resume(returning: data)
        }
    }
}
