import Foundation
import SwiftUI
import UIKit
import Combine
import Catalog
import CameraKit
import OverlayKit

/// 主屏 ViewModel：组合 Catalog + Camera + 各层 opacity/visibility + 用户图。
/// 状态全部 @Published 给 SwiftUI 主屏订阅。
@MainActor
final class CameraViewModel: ObservableObject {

    // MARK: Catalog

    @Published private(set) var compositions: [Composition] = []
    @Published var selectedComposition: Composition? = nil
    @Published var compositionPickerVisible: Bool = false

    // MARK: Camera (re-export from controller)

    let camera = CameraController()
    @Published var initError: String? = nil

    // MARK: Overlay opacity / visibility — UX simplification
    //
    // 移除原 per-layer opacity slider + visibility toggle 矩阵。
    // Reason: guide PNG + tips text render as a bound pair, so tweaking one
    // side alone produced odd states ("text floating with no line" / "line with
    // no text"); the issue only grows as more compositions are added.
    //
    // 新 UX：
    //   - 显示 = 选了构图/导入了用户图，自动 full opacity 渲染
    //   - 清空 = 「清空」按钮一键 reset 所有 overlay
    //
    // OverlayKit 的 `opacity:` 形参保留（带默认值），调用点固定传 1.0，
    // 给未来留口子。

    /// 选中的 multi-variant pose（如 fibonacci 的 standing/sitting/walking）。
    /// nil 时如果 composition 有 `poses[]`，view 会取第一个；否则用 `localizedPose`。
    @Published var selectedPoseVariantId: String? = nil

    // MARK: User image overlay

    @Published var userImage: UIImage? = nil
    @Published var userImageIsLandscape: Bool = false

    // MARK: Preview backdrop (Issue #19 — 临时/调试)
    //
    // 【临时 / 调试用】模拟器无真相机，AVFoundation 取景黑屏，截不到商店图。
    // 用户在设置页挑一张图设进这里 → previewArea 最底层以**不透明**方式
    // 盖住相机预览（不是 UserImageOverlay 那种半透明蒙版），构图引导线 / pose / UI
    // 照常叠其上 → 直接截图。真机/模拟器都能用。
    // v3（Issue #19 第3版）：底图不再死铺满，可由 backdropTransform 独立缩放/平移（见下）。
    // 与 `userImage`（半透明构图蒙版，走 overlayTransform 容器）语义互不干扰。
    // 日后摘除：搜 "Issue #19" / `previewBackdropImage`。
    @Published var previewBackdropImage: UIImage? = nil

    // MARK: Preview backdrop transform (Issue #19 v3 — 临时/调试，可独立缩放/平移)
    //
    // 【临时 / 调试用】演示截图工作流需要「两层各自可调」：取景底图自身能被用户
    // 自由缩放 / 平移到合适大小位置，再叠上现有构图蒙版（overlayTransform）。
    // 因此 backdrop 拥有一套**独立**于 overlayTransform 的 transform。
    //   - `backdropTransform`：底图自身的 scale + translation（identity = 铺满后不变）。
    //   - `backdropAdjustMode`：双指手势分时归属。
    //       true  → 双指 pinch/pan 调「取景底图」（本轮新增能力）
    //       false → 双指 pinch/pan 调「构图蒙版」(overlayTransform，现状不变)
    // 底图缩放范围放宽到 0.2x ~ 5.0x（比 overlay 的 0.5~3.0 更自由，底图要能缩很小 / 放很大）。
    // 日后摘除：搜 "Issue #19" / `backdropTransform` / `backdropAdjustMode`。
    @Published var backdropTransform: OverlayTransform = .identity
    @Published var backdropAdjustMode: Bool = false

    // MARK: Capture feedback

    @Published var showShutterFlash: Bool = false
    @Published var lastCapturedImage: UIImage? = nil
    @Published var showSavedToast: Bool = false
    @Published var saveErrorMessage: String? = nil

    // MARK: Focus circle

    @Published var focusIndicatorPoint: CGPoint? = nil
    @Published var showFocusCircle: Bool = false

    // MARK: Overlay transform (Issue #4 / #5)
    //
    // 三层蒙版（Photo + Guide + Pose）**共享**的 scale + translation。
    // 不持久化：每次切构图 / 重启 / 列表刷新都应重置到 identity。
    @Published var overlayTransform: OverlayTransform = .identity

    // Issue #11
    /// 当前是否在“调蒙版模式”（long-press 进入）。
    /// - true  → pinch / 2-指 pan 给 overlay
    /// - false → pinch 给 camera zoom，2-指 pan no-op
    @Published var overlayAdjustMode: Bool = false
    /// 进入调蒙版模式后 “调整蒙版中（点击屏幕退出）” toast 的可见状态。1.5s 后自动隐。
    @Published var overlayAdjustToastVisible: Bool = false
    /// 1.5s toast 自动隐藏定时器。
    private var overlayAdjustToastTask: Task<Void, Never>?
    /// 预览区可视尺寸（CameraView 在 GeometryReader 里回写）。拖动边界计算需要。
    @Published var previewSize: CGSize = .zero

    // MARK: Removed per-layer opacity sliders (ActiveSlider enum + activeSlider).

    private let catalogLoader = CatalogLoader()

    /// 订阅 `camera` 的 `objectWillChange`，转发到 VM 自身的 publisher。
    ///
    /// 背景（build 1006 -> 1007 修复）：
    /// `CameraController` 是独立的 `ObservableObject`，它内部 `@Published` 的
    /// `position` / `currentZoom` 变化**不会**冒泡到持有它的 VM。
    /// SwiftUI 视图（CameraView / TopToolbar / BottomBar）订阅的是 `@StateObject vm`，
    /// 所以前后摄切换、zoom 改变后 **UI 不重绘** ——
    /// 用户感受就是「按钮点了没反应」（isFrontCamera 不变、zoom 数字停滞）。
    ///
    /// 修法：手工把 `camera.objectWillChange` 桥接到 `self.objectWillChange`。
    /// 一行 Combine sink，保证两条 publish 链路汇合。
    private var cameraSub: AnyCancellable?

    init() {
        cameraSub = camera.objectWillChange.sink { [weak self] _ in
            // CameraController 是 @MainActor，objectWillChange 在主线程触发；
            // self.objectWillChange 也只能在主线程 send。
            self?.objectWillChange.send()
        }
    }

    // MARK: Bootstrap

    func bootstrap() async {
        do {
            self.compositions = try catalogLoader.loadCached()
        } catch {
            self.initError = "Failed to load catalog: \(error)"
        }
        do {
            try await camera.configure()
        } catch {
            self.initError = "\(error)"
        }
    }

    // MARK: Composition picker

    func selectComposition(_ c: Composition) {
        selectedComposition = c
        // 切换构图时重置 variant 选择，让 PoseOverlay 用 poses[0]
        selectedPoseVariantId = c.poses?.first?.id
        compositionPickerVisible = false
        // 用户图与 composition 互斥
        userImage = nil
        // Issue #5：切构图重置 overlay transform
        overlayTransform = .identity
        // Issue #11: switching composition exits overlay-adjust mode
        overlayAdjustMode = false
        overlayAdjustToastVisible = false
        // Selecting a composition shows it at full opacity; no per-layer activation needed.
    }

    /// 当前应显示的 pose path（综合英文 fallback + variant 选择）。
    func currentPosePath(english: Bool) -> String? {
        guard let c = selectedComposition else { return nil }
        if let vs = c.poses, !vs.isEmpty {
            let pick = vs.first(where: { $0.id == selectedPoseVariantId }) ?? vs[0]
            return pick.pose
        }
        return c.localizedPose(english: english)
    }

    func clearComposition() {
        selectedComposition = nil
    }

    /// One-shot reset of every overlay (composition + pose variant + user image).
    /// "Clear = clear all" is the only reversible action in this UX; to bring overlays
    /// back, the user picks a composition or re-imports an image (deliberately no
    /// separate "show" button, so we never resurrect an empty overlay).
    func clearAll() {
        selectedComposition = nil
        selectedPoseVariantId = nil
        userImage = nil
        overlayTransform = .identity
        overlayAdjustMode = false
        overlayAdjustToastVisible = false
    }

    func togglePicker() {
        compositionPickerVisible.toggle()
    }

    // MARK: Capture

    func takePhoto() async {
        // 100ms 白闪反馈
        showShutterFlash = true
        try? await Task.sleep(nanoseconds: 100_000_000)
        showShutterFlash = false

        do {
            let data = try await camera.capturePhoto()
            let img = UIImage(data: data)
            lastCapturedImage = img
            let saved = (try? await camera.savePhotoToLibrary(data)) ?? false
            if saved {
                await flashSavedToast()
            } else {
                saveErrorMessage = String(localized: "save.failed",
                                           defaultValue: "保存失败")
            }
        } catch {
            saveErrorMessage = "\(error)"
        }
    }

    private func flashSavedToast() async {
        showSavedToast = true
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        showSavedToast = false
    }

    // MARK: Focus

    func handleTapFocus(at point: CGPoint, devicePoint: CGPoint) {
        camera.focus(atDevicePoint: devicePoint)
        focusIndicatorPoint = point
        showFocusCircle = true
        Task {
            // FocusReticle 内部动画：0.12s appear + 0.5s hold + 0.2s fade = ~0.82s。
            // 为了完整跳完再从树里移除，这里等 0.85s。
            try? await Task.sleep(nanoseconds: 850_000_000)
            if focusIndicatorPoint == point {
                showFocusCircle = false
            }
        }
    }

    // MARK: User image (gallery)

    func setUserImage(_ image: UIImage?) {
        userImage = image
        if let img = image {
            userImageIsLandscape = img.size.width > img.size.height
            selectedComposition = nil
            compositionPickerVisible = false
            overlayTransform = .identity
        }
    }

    // MARK: Preview backdrop (Issue #19 — 临时/调试)

    /// 【临时 / 调试】设取景底图。不动 `userImage` 蒙版语义，不动相机 session。
    /// 新设一张底图时重置 backdropTransform 到 identity（从铺满状态开始调）。
    func setPreviewBackdrop(_ image: UIImage?) {
        previewBackdropImage = image
        // 换新图→ transform 回 identity，避免沿用上一张的缩放/位置。
        backdropTransform = .identity
    }

    /// 【临时 / 调试】清除取景底图 → 恢复真相机预览（模拟器会恢复黑屏）。
    /// 同时重置 backdropTransform 并关 backdropAdjustMode（避免残留调背景模式）。
    func clearPreviewBackdrop() {
        previewBackdropImage = nil
        backdropTransform = .identity
        backdropAdjustMode = false
    }

    // MARK: Backdrop transform handlers (Issue #19 v3 — 临时/调试)
    //
    // 仿现有 overlay 那 5 个方法（update*Live/end*/reset），但用**底图专用 clamp**
    // （minScale 0.2 / maxScale 5.0）让底图能更自由地缩放。为不改动 OverlayKit 的
    // 共享 OverlayTransformConfig（minScale 0.5 / maxScale 3.0，overlay 依赖不变），
    // 这里用本地常量 + 复用 OverlayTransformMath.sanitizeTranslation 的 viewSize/clamp 逻辑。
    // scale 的 clamp/橡皮筋/1.0x 吸附用本地 sanitizeBackdropScale（镜像 math helper 的公式）。

    /// 底图缩放范围（比 overlay 放宽，底图要能自由摆）。
    private static let backdropMinScale: CGFloat = 0.2
    private static let backdropMaxScale: CGFloat = 5.0

    /// 底图 scale 清洗：clamp 到 [0.2, 5.0] + 1.0x 吸附 + 越界橡皮筋。
    /// 镜像 OverlayTransformMath.sanitizeScale 的公式，只是边界换成底图专用值。
    private static func sanitizeBackdropScale(_ raw: CGFloat, live: Bool) -> CGFloat {
        let lo = backdropMinScale
        let hi = backdropMaxScale
        // 1.0x 吸附（复用 overlay 的 snapZone）。
        if abs(raw - 1.0) < OverlayTransformConfig.snapZone { return 1.0 }
        if raw >= lo && raw <= hi { return raw }
        if !live { return min(max(raw, lo), hi) }
        let resist = OverlayTransformConfig.rubberBandResistance
        if raw < lo {
            return lo - (lo - raw) * resist
        } else {
            return hi + (raw - hi) * resist
        }
    }

    /// 是否允许底图手势（有底图 + 处于调背景模式时才有意义）。
    var backdropGestureEnabled: Bool {
        previewBackdropImage != nil && backdropAdjustMode
    }

    /// 切换调背景 / 调构图模式（取景区临时按钮调）。
    func toggleBackdropAdjustMode() {
        // 没底图时不允许进调背景模式。
        guard previewBackdropImage != nil else {
            backdropAdjustMode = false
            return
        }
        let haptic = UIImpactFeedbackGenerator(style: .light)
        haptic.impactOccurred()
        withAnimation(.easeOut(duration: 0.15)) {
            backdropAdjustMode.toggle()
        }
    }

    func updateBackdropScaleLive(_ raw: CGFloat) {
        backdropTransform.scale = Self.sanitizeBackdropScale(raw, live: true)
    }

    func endBackdropScale() {
        let final = Self.sanitizeBackdropScale(backdropTransform.scale, live: false)
        let finalT = OverlayTransformMath.sanitizeTranslation(backdropTransform.translation,
                                                              viewSize: previewSize,
                                                              scale: final,
                                                              live: false)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            backdropTransform = OverlayTransform(scale: final, translation: finalT)
        }
    }

    func updateBackdropTranslationLive(_ raw: CGSize) {
        backdropTransform.translation = OverlayTransformMath.sanitizeTranslation(
            raw,
            viewSize: previewSize,
            scale: backdropTransform.scale,
            live: true
        )
    }

    func endBackdropTranslation() {
        let final = OverlayTransformMath.sanitizeTranslation(backdropTransform.translation,
                                                             viewSize: previewSize,
                                                             scale: backdropTransform.scale,
                                                             live: false)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            backdropTransform.translation = final
        }
    }

    func resetBackdropTransform() {
        withAnimation(.easeOut(duration: OverlayTransformConfig.resetAnimationDuration)) {
            backdropTransform = .identity
        }
    }

    // MARK: Overlay transform handlers (Issue #4 / #5)

    /// 是否允许蒙版手势（有构图或用户图时为 true）。
    var overlayGestureEnabled: Bool {
        selectedComposition != nil || userImage != nil
    }

    func updateOverlayScaleLive(_ raw: CGFloat) {
        overlayTransform.scale = OverlayTransformMath.sanitizeScale(raw, live: true)
    }

    func endOverlayScale() {
        let final = OverlayTransformMath.sanitizeScale(overlayTransform.scale, live: false)
        // 同时对 translation 在新 scale 下重算边界。
        let finalT = OverlayTransformMath.sanitizeTranslation(overlayTransform.translation,
                                                              viewSize: previewSize,
                                                              scale: final,
                                                              live: false)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            overlayTransform = OverlayTransform(scale: final, translation: finalT)
        }
    }

    func updateOverlayTranslationLive(_ raw: CGSize) {
        overlayTransform.translation = OverlayTransformMath.sanitizeTranslation(
            raw,
            viewSize: previewSize,
            scale: overlayTransform.scale,
            live: true
        )
    }

    func endOverlayTranslation() {
        let final = OverlayTransformMath.sanitizeTranslation(overlayTransform.translation,
                                                             viewSize: previewSize,
                                                             scale: overlayTransform.scale,
                                                             live: false)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            overlayTransform.translation = final
        }
    }

    func resetOverlayTransform() {
        withAnimation(.easeOut(duration: OverlayTransformConfig.resetAnimationDuration)) {
            overlayTransform = .identity
        }
    }

    // MARK: Overlay adjust mode (Issue #11)

    /// 长按进入调蒙版模式。并弹出 1.5s toast。重入重置定时器。
    func enterOverlayAdjust() {
        guard overlayGestureEnabled else { return }
        withAnimation(.easeOut(duration: 0.15)) {
            overlayAdjustMode = true
            overlayAdjustToastVisible = true
        }
        // 触觉反馈
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()
        // 1.5s 后隐藏 toast（但保留模式）
        overlayAdjustToastTask?.cancel()
        let t = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                self.overlayAdjustToastVisible = false
            }
        }
        overlayAdjustToastTask = t
    }

    /// 退出调蒙版模式（单击屏幕 / 切构图 / clear 都调）。
    func exitOverlayAdjust() {
        guard overlayAdjustMode || overlayAdjustToastVisible else { return }
        overlayAdjustToastTask?.cancel()
        overlayAdjustToastTask = nil
        withAnimation(.easeOut(duration: 0.2)) {
            overlayAdjustMode = false
            overlayAdjustToastVisible = false
        }
    }
}