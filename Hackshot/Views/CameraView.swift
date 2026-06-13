import SwiftUI
import PhotosUI
import Catalog
import CameraKit
import OverlayKit

/// Main camera screen.
struct CameraView: View {
    @StateObject private var vm = CameraViewModel()
    @StateObject private var orientation = OrientationManager()
    /// zoom-arc-trigger-v2 §3 — ZoomArc 召唤通道：药丸 chip tap/drag
    /// → coordinator.activate() / publishPan() → ZoomArc onChange → spring 入场。
    /// ⚠️ **不在** BottomBar 上方加任何 invisible 全宽热区（v1 灾难根源）。
    @StateObject private var zoomArcCoordinator = ZoomArcCoordinator()
    @State private var showSettings: Bool = false
    /// build 1052 / feat/mask-into-composition-picker —— PhotosPicker 宿主从 BottomBar 搬上来。
    /// CompositionPicker 里的"自定义"大卡 tap → onSelectCustomMask 回调 → showMaskPicker = true
    /// → 弹系统相册 → 选中后 onChange 走 loadMaskImage → vm.setUserImage。
    /// 上屏危 PhotosPicker 之前顺手把下面 CompositionPicker 隐起来，避免 sheet 与 picker 叠在一起。
    @State private var maskPickerItem: PhotosPickerItem? = nil
    @State private var showMaskPicker: Bool = false
    /// 读取 SwiftUI 环境 locale（LocalizationManager 注入），代替老的 `Locale.current`。
    /// 这样应用内语言切换后 overlay 中英文能立即跟随。
    @Environment(\.locale) private var envLocale

    var body: some View {
        // SwiftUI safe-area 文档：`.ignoresSafeArea()` 默认作用于它被调用的那个 view 的整个
        // 边界框，并向下传递给子树。所以**必须选择性地只对预览底层调用**，否则会把整个
        // 视图层连同 TopToolbar 一起拉进 status bar / Dynamic Island 下方。
        // https://developer.apple.com/documentation/swiftui/view/ignoressafearea(_:edges:)
        //
        // 修法：只让相机预览 + 背景色 ignore safe area（全屏铺满），
        // TopToolbar 用 `.overlay(alignment: .top)` 挂在外层 —— overlay 默认尊重 safe area，
        // SwiftUI 会自动把它推到 status bar / Dynamic Island 下方（44-59pt，机型自适应）。
        // 布局策略（feat/toolbar-floating-icons-only）：
        // - previewArea 通过 `.ignoresSafeArea(edges: .top)` 把相机预览铺到屏幕物理顶端
        //   （灵动岛 / 状态栏会盖住一小条画面 —— 用户已接受，标准 iOS 系统相机做法）。
        //   只 ignore 顶部，**不** ignore 底部：bottomBar 仍坐在 safe area 内，不会被 Home Indicator 吃。
        // - GeometryReader 在 previewArea 内层，跟随 ignoresSafeArea 一起拿到「全屏物理高度」
        //   的 geo.size，所以 Photo/Guide/Pose overlay 的归一化映射依旧对齐真实预览帧。
        // - TopToolbar 走外层 ZStack 的 `.overlay(alignment: .top)`，**不**继承 previewArea 的
        //   ignoresSafeArea，SwiftUI 会自动把它推到 status bar / 灵动岛**下方**，浮在预览之上。
        //   关键前提：HackshotApp 根 view 不能再调用 `.ignoresSafeArea()`，否则 safe area 抹零，
        //   图标会重新缩到 y=0 被状态栏盖住（build 1003 的回归）。
        ZStack(alignment: .bottom) {
            OverlayTokens.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                previewArea
                bottomBar
                    .background(OverlayTokens.bg)
            }

            // Issue #10 / zoom-arc-trigger-v2 (Bug fix build 1035):
            // ZoomArc 以前装在 bottomBar VStack 里，浮现时会挤压预览帧。
            // 现在抽出来贴到外层 ZStack 的底部（alignment: .bottom），
            // 叠加在 previewArea 之上；隐藏态 opacity=0 + allowsHitTesting=false，
            // 跟外层 VStack 布局无关——不再影响 previewArea 的高度。
            //
            // Issue #17 v3 — ⚠️ ZoomArc 已搬到独立 `.overlay(alignment: .bottom)` 层
            //   （见下方 `.overlay` 修饰符）。原因：上一版 (#17 v1/v2) 把 ZoomArc 与
            //   ClearOverlayButton 放在同一外层 ZStack(.bottom) 里，导致 SwiftUI 在
            //   `vm.overlayGestureEnabled` 翻转时对整层执行 layout/animation pass，
            //   ZoomArc 的水平中心被 X 按钮（`.frame(maxWidth:.infinity,alignment:.trailing)
            //   + .padding(.trailing,16)`）的 frame proposal 干扰，整条弧向右偏。
            //   独立 overlay 后两者不共享父容器，物理隔离。
            // 这里保留位置说明，但**不再**在此处挂 ZoomArc。

            // Issue #15 / #17 v3 — X 按钮同样搬到独立 `.overlay(alignment: .bottomTrailing)`
            //   层（见下方）。理由同上：让它与 ZoomArc 不共享父，X 的 layout 永远影响不到 arc。
        }
        // Issue #17 v3 —— ZoomArc 独占一层 overlay，alignment: .bottom，
        //   父容器是整个 body（外层 ZStack 的 parent frame），与 X 按钮、CompositionPicker
        //   等 overlay **完全不共享 ZStack**。`.frame(maxWidth: .infinity)` 来自 ZoomArc
        //   内部的 arcView，结合 alignment: .bottom 保证水平居中、贴底。
        .overlay(alignment: .bottom) {
            ZoomArc(camera: vm.camera,
                    orientation: orientation.orientation,
                    coordinator: zoomArcCoordinator)
                .padding(.bottom, 120)
                .allowsHitTesting(true)
        }
        // Issue #17 v3 —— X 按钮独占一层 overlay，绝对定位到右下角。
        //   用 `.padding(.trailing,16).padding(.bottom,102)` 配合 alignment: .bottomTrailing；
        //   由于这层 overlay 里只有 X 一个 view，且它自身 intrinsic size = 44×44，
        //   对 parent frame 无 layout 反推压力，**不会**影响其他 overlay（含 ZoomArc）。
        //   transition 仍用 .opacity（scale anchor 在跨层时容易漂）。
        .overlay(alignment: .bottomTrailing) {
            if vm.overlayGestureEnabled {
                ClearOverlayButton {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    vm.clearAll()
                }
                .padding(.trailing, 16)
                .padding(.bottom, 102) // BottomBar ~90pt + 规范距 12pt
                .transition(.opacity)
            }
        }
        // TopToolbar 已并入 BottomBar（feat/privacy-url-fix-and-toolbar-to-bottom）：
        // 翻摄 + 设置回调直接由 BottomBar 触发，顶栏视图整个删除，预览区净化。
        //
        // build 1051 / feat/ui-cleanup-picker-clear-bottombar — Change 1：
        // CompositionPicker 弹出时**点 picker 以外区域自动收起**。
        // 实现：在 picker 后面铺一层透明全屏 scrim（contentShape rect 拿到完整 hit-test），
        //   tap → 关 picker。scrim 与 picker 同在这一层 overlay 内，picker 自身 zIndex 更高，
        //   所以 picker 内部 tab / grid / chevron 仍正常响应；scrim 只兜住 picker frame 之外的点击。
        // ⚠️ 不要把 scrim 装到外层 ZStack —— 那样会盖住底栏按钮（构图按钮自身也会被吃 tap），
        //   导致用户「再点构图按钮关 picker」的肌肉记忆失效，且快门 / 翻摄等按钮也会被吞。
        //   挂在这个 `.overlay(alignment: .bottom)` 里，**它只渲染在 VStack(preview+bottomBar) 之上**，
        //   但 `.overlay` 默认对齐底部仍然撑满父 frame —— 所以再加一个外层 ZStack 把 scrim 撑成全屏
        //   而 picker 走 bottom alignment。BottomBar 在 VStack 内、与 overlay 层属同一外层 ZStack 的
        //   并列子，按钮的 hit-test 依然在 overlay scrim 之**上**（按钮在 overlay 之前的 VStack 内）？
        //   ——SwiftUI 的 `.overlay` 永远画在被叠加 view 之上，所以 scrim 实际**会**盖到 BottomBar。
        //   解决：scrim 给一个 `.frame(maxHeight: .infinity)` 但顶端 padding 留出来；同时排除 BottomBar
        //   区域的方法是用一个 VStack：上面是全宽 scrim Spacer 吃 tap，下面是 picker 占据底部 45%。
        //   这样 scrim 只覆盖 preview 区，BottomBar 由于在 picker 之外、且 picker 占满 overlay 底部，
        //   底栏会被 picker 物理遮挡——这是 v2 既有行为（picker 弹起来本来就盖底栏），不变。
        .overlay {
            if vm.compositionPickerVisible {
                VStack(spacing: 0) {
                    // 透明 scrim：占据 picker 上方所有空间，tap 关 picker。
                    // contentShape rect 让透明区域也参与 hit-test。
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { vm.compositionPickerVisible = false }
                    CompositionPicker(
                        compositions: vm.compositions,
                        selected: vm.selectedComposition,
                        onSelect: vm.selectComposition,
                        onClose: { vm.compositionPickerVisible = false },
                        hasCustomMask: vm.userImage != nil,
                        onSelectCustomMask: {
                            // 先收 picker，再弹 PhotosPicker——避免底部抽屉与系统 sheet 同屏。
                            vm.compositionPickerVisible = false
                            showMaskPicker = true
                        }
                    )
                    .transition(.move(edge: .bottom))
                }
                .zIndex(10)
            }
        }
        .overlay {
            if vm.showSavedToast {
                VStack {
                    Spacer()
                    SavedToast()
                        .padding(.bottom, 80)
                }
                .transition(.opacity)
                .zIndex(20)
                .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: vm.compositionPickerVisible)
        .animation(.easeInOut(duration: 0.2),  value: vm.showSavedToast)
        // Issue #13 — X 按钮 transition 需 spring(response:0.3, dampingFraction:0.7)。
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: vm.overlayGestureEnabled)
        // Issue #19 v3 — 取景底图出现/消失 + 调背景模式切换的轻动画（控件深入浅出）。
        .animation(.easeInOut(duration: 0.2), value: vm.previewBackdropImage != nil)
        .animation(.easeOut(duration: 0.15), value: vm.backdropAdjustMode)
        .preferredColorScheme(.dark)
        .task {
            await vm.bootstrap()
            orientation.start()
        }
        .onDisappear { orientation.stop() }
        .alert("camera.error.title",
               isPresented: Binding(
                get: { vm.initError != nil },
                set: { if !$0 { vm.initError = nil } }
               )) {
            Button("alert.ok", role: .cancel) { vm.initError = nil }
        } message: {
            Text(vm.initError ?? "")
        }
        // iOS 16 兼容写法（两参数闭包）。`onChange(of:initial:_:)` 双参数版本要求 iOS 17。
        .sheet(isPresented: $showSettings) {
            SettingsView(vm: vm)
        }
        // build 1052 / feat/mask-into-composition-picker —— 自定义蒙版 PhotosPicker。
        // 从 BottomBar 搬上来，宿主换成 CameraView；onChange 后异步载图 → vm.setUserImage。
        .photosPicker(isPresented: $showMaskPicker,
                      selection: $maskPickerItem,
                      matching: .images,
                      photoLibrary: .shared())
        .onChange(of: maskPickerItem) { newItem in
            Task { await loadMaskImage(from: newItem) }
        }
    }

    // MARK: - Custom mask helpers (build 1052)

    /// PhotosPickerItem → UIImage → vm.setUserImage。
    /// 从 BottomBar 原封装原样搬过来：loadTransferable(Data.self) → UIImage(data:) → 主线程赋值。
    /// 载完清零 maskPickerItem，使同一张图被重选也能触发 onChange。
    private func loadMaskImage(from item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let img = UIImage(data: data) {
                await MainActor.run { vm.setUserImage(img) }
            }
        } catch {
            // 静默失败：蒙版不是必产物，不弹 alert 骚扰用户。
            // 考虑后续加个 SavedToast 风格的提醒，本次不伸。
        }
        await MainActor.run { maskPickerItem = nil }
    }

    // MARK: - Preview + overlays

    private var previewArea: some View {
        // ⚠️ `.ignoresSafeArea(edges: .top)` 作用在 GeometryReader 外层 —— 整个预览 + 所有
        // overlay 子层一起延伸到屏幕物理顶端。geo.size.height 会包含灵动岛/状态栏占据的
        // 那一小条，PhotoOverlay/GuideOverlay/PoseOverlay 的归一化坐标系（铺满父 frame）依旧
        // 对齐真实预览帧，不会出现「overlay 比 preview 矮一截、顶上留空白」的情况。
        // 只 ignore .top：底部仍由外层 VStack 中的 bottomBar 顶住（在 safe area 内）。
        GeometryReader { geo in
            ZStack {
                // Tap-to-focus 走 CameraPreview 内置的 UITapGestureRecognizer，
                // 通过 AVCaptureVideoPreviewLayer.captureDevicePointConverted 拿到
                // 精确的设备归一化坐标（aspect-fill 裁切下 SwiftUI geo.size 近似会偏，
                // 这里直接走真实 preview layer 的换算）。
                //
                // Issue #4 / #5: overlay gestures (pinch + 2-finger pan + double-tap reset) live on CameraPreview
                // 内置的 view 上，与 tap-to-focus 同一识别链。overlayGestureEnabled 为 false 时 pinch/pan/double
                // 全 disable，单点对焦不被 require-fail 延迟。
                CameraPreview(session: vm.camera.session)
                    .onPreviewTap { devicePoint, viewPoint in
                        // Issue #11: in overlay-adjust mode, a single tap exits the mode (no focus).
                        if vm.overlayAdjustMode {
                            vm.exitOverlayAdjust()
                            return
                        }
                        vm.handleTapFocus(at: viewPoint, devicePoint: devicePoint)
                    }
                    .installOverlayGestures(OverlayGestureConfig(
                        // Issue #19 v3 — 取景底图调整模式下，即使没选构图也要能调背景
                        // → enabled 条件含 backdropAdjustMode（原仅 overlayGestureEnabled）。
                        // 这样 CameraPreview.updateUIView 里 pan/doubleTap 才会在只调背景时也 isEnabled=true。
                        enabled: vm.overlayGestureEnabled || vm.backdropAdjustMode,
                        // Issue #12 — Product 手势契约（note 6067 §2）：
                        // 「不把相机预览的 pinch 重新接回 videoZoomFactor，变焦只走 ZoomArc」。
                        // 因此双指 pinch / 双指 pan 在 CameraPreview 上**永远**指向 overlay（非相机 zoom）。
                        cameraZoomEnabled: false,
                        // Issue #12 / #19 v3 — mode 始终返回 .overlay，让双指 pan 始终生效（CameraPreview.handlePan
                        // 仅在 mode()==.overlay 时干活）。**手势分流不靠 mode，而靠下面回调内按
                        // vm.backdropAdjustMode 把值打到 backdrop 或 overlay**。
                        mode: { .overlay },
                        // 当前 scale/translation 按模式返回对应对象（pinch/pan began 时锁 base 用）。
                        currentScale: { vm.backdropAdjustMode ? vm.backdropTransform.scale : vm.overlayTransform.scale },
                        currentTranslation: { vm.backdropAdjustMode ? vm.backdropTransform.translation : vm.overlayTransform.translation },
                        currentCameraZoom: { vm.camera.currentZoom },
                        // 手势分流：backdropAdjustMode → 打到 backdrop；否则→ 打到 overlay（现状）。
                        onScaleChanged: { vm.backdropAdjustMode ? vm.updateBackdropScaleLive($0) : vm.updateOverlayScaleLive($0) },
                        onScaleEnded: { vm.backdropAdjustMode ? vm.endBackdropScale() : vm.endOverlayScale() },
                        onTranslationChanged: { vm.backdropAdjustMode ? vm.updateBackdropTranslationLive($0) : vm.updateOverlayTranslationLive($0) },
                        onTranslationEnded: { vm.backdropAdjustMode ? vm.endBackdropTranslation() : vm.endOverlayTranslation() },
                        onDoubleTapReset: { vm.backdropAdjustMode ? vm.resetBackdropTransform() : vm.resetOverlayTransform() },
                        // Issue #12 — 以下三个 camera-zoom 回调全部 no-op（pinch 不再控制相机 zoom）。
                        onCameraZoomBegan: { /* no-op — pinch 永远走 overlay/backdrop */ },
                        onCameraZoomChanged: { _ in /* no-op */ },
                        onCameraZoomEnded: { /* no-op */ },
                        // Issue #12 — long-press 不再切「调蒙版模式」（pinch 直接就是 overlay）。
                        // 保留挂钩为 no-op，避免 OverlayGestureConfig 构造器签名漂移。
                        onLongPressEnterOverlayEdit: { /* no-op — overlay 模式始终开启 */ }
                    ))

                // Issue #19 v3 —【临时 / 调试】取景底图（可独立缩放/平移）。
                // 用户在设置页选的「取景底图」铺在 CameraPreview 之上、所有构图 overlay 之下，
                // 以**不透明**方式盖住相机预览（模拟器黑屏 / 真机实景），便于截商店图 / 演示图。
                //
                // v3 改动（本轮核心）：不再「死铺满 + 不可调」（v2 MR!70 的 allowsHitTesting(false)+死铺），
                //   改成**跟随 backdropTransform** 缩放/平移：初始 scaledToFill 铺满预览帧（不透明底），
                //   然后 .scaleEffect(scale) + .offset(translation) 让用户可自由调到合适大小位置。
                //   clipToPreview：裁到预览帧边界，像真取景器一样只在取景区内可见。
                // opacity=1.0（实色不透明，区分于 UserImageOverlay 半透明蒙版）。
                // 仍 allowsHitTesting(false)：手势走 CameraPreview 层（双指按 backdropAdjustMode 分流）。
                // 日后摘除：删此 if 块 + VM 的 backdrop* + 设置页按钮即可。
                if let backdrop = vm.previewBackdropImage {
                    Image(uiImage: backdrop)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        // 跟随底图独立 transform（与 overlayTransform 互不干扰）。
                        .scaleEffect(vm.backdropTransform.scale, anchor: .center)
                        .offset(x: vm.backdropTransform.translation.width,
                                y: vm.backdropTransform.translation.height)
                        // 裁到预览帧：底图缩放/平移后只在取景区内可见（真取景器观感）。
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        // 实时跟手，动画由 VM 在 end*/reset 时 withAnimation 包。
                        .animation(nil, value: vm.backdropTransform)
                        .allowsHitTesting(false)
                }

                // Issue #5：Photo / Guide / Pose 三层共享同一个 transform。
                // 用户图蒙版（UserImageOverlay）也跟随该 transform。
                //
                // Issue #20 — 叠构图后背景图+构图线一起右偏 ~1/15 屏宽的根治。
                // 根因：OverlayTransformableContainer.body = content().scaleEffect().offset()，**无 frame**，
                //   其 layout 尺寸 = 内容 intrinsic 尺寸。内层 PhotoOverlay 竖屏分支是
                //   `Image(...).resizable().scaledToFill()`（无 frame），向 ZStack 申请**原图 intrinsic 宽**
                //   （> geo.width）。一旦选了构图，PhotoOverlay 出现 → 撑大 previewArea 的 ZStack 自身宽度 →
                //   所有 `.center` 对齐子层（含已锁 frame 但用 `.scaleEffect(anchor:.center)` 的 backdrop）
                //   相对屏幕整体右移 ≈ 溢出量一半 ≈ 6.7%（这是 ZoomChip 偏移 bug L383 的同根，那次只补了 chip）。
                //
                // 修法（最小精准，不动任何 transform 数学 / overlay 渲染逻辑，只加 layout 约束）：
                //   ① 容器调用处 `.frame(geo.size)` 锁死容器对外的 layout 尺寸 = 预览帧；
                //      scaleEffect 是**渲染变换、不影响 layout bounds**，所以最外层锁 frame 后
                //      内部图再大也不撑宽 ZStack，构图线仍能被 overlayTransform 自由缩放/平移。
                //   ② 容器内 ZStack 也 `.frame(geo.size)` 加固，防单层 intrinsic 在容器内部外溢。
                //   ③ `.clipped()` 把溢出渲染裁到预览帧边界。
                OverlayTransformableContainer(transform: vm.overlayTransform) {
                    ZStack {
                        if let c = vm.selectedComposition {
                            PhotoOverlay(composition: c,
                                         opacity: 1.0,
                                         visible: true,
                                         english: isEnglishLocale,
                                         orientation: orientation.orientation)
                        }
                        if let c = vm.selectedComposition {
                            GuideOverlay(composition: c,
                                         opacity: 1.0,
                                         visible: true,
                                         english: isEnglishLocale,
                                         orientation: orientation.orientation)
                        }
                        if let c = vm.selectedComposition, c.hasPose {
                            PoseOverlay(composition: c,
                                        opacity: 1.0,
                                        visible: true,
                                        english: isEnglishLocale,
                                        overridePath: vm.currentPosePath(english: isEnglishLocale),
                                        orientation: orientation.orientation)
                        }
                        if vm.userImage != nil {
                            UserImageOverlay(image: vm.userImage,
                                             opacity: 1.0,
                                             isLandscape: vm.userImageIsLandscape)
                        }
                    }
                    // ② 加固：锁死容器内 ZStack 的 layout 尺寸 = 预览帧，
                    //   即便 PhotoOverlay 单层 intrinsic 宽 > geo.width 也不在容器内部把布局上下文撑大。
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                // ① 根治：锁死容器对外 layout 尺寸 = 预览帧（scaleEffect 不影响 layout bounds，
                //   故此处 frame 能阻止内部图撑宽外层 previewArea 的 ZStack）。
                .frame(width: geo.size.width, height: geo.size.height)
                // ③ 溢出裁到预览帧边界（缩放后构图线/图只在取景区内可见）。
                .clipped()

                // Tips overlay (top-left area)
                if let c = vm.selectedComposition {
                    VStack {
                        HStack {
                            TipsOverlay(
                                lines: c.tipLines(english: isEnglishLocale),
                                opacity: 1.0,
                                visible: true,
                                orientation: orientation.orientation
                            )
                            .padding(.leading, 16)
                            Spacer()
                        }
                        .padding(.top, 60)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                }

                // Composition title (top center) — 横屏跟 tips 一起反向旋转
                if let c = vm.selectedComposition {
                    VStack {
                        Text(c.displayName(english: isEnglishLocale))
                            .font(.caption.bold())
                            .foregroundStyle(OverlayTokens.warmWhite)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(OverlayTokens.bg.opacity(0.5), in: Capsule())
                            .rotationEffect(orientation.orientation.textRotation)
                            .animation(.easeInOut(duration: 0.3), value: orientation.orientation)
                            .padding(.top, 60)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                }

                // Focus indicator (F-05)—黄色方框，0.5s 后淑出
                if vm.showFocusCircle, let p = vm.focusIndicatorPoint {
                    FocusReticle()
                        .position(p)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                        .id("\(p.x)-\(p.y)") // 让每次点击重新触发 appear 动画（CGPoint 在 iOS 18- 不是 Hashable，转 String）
                }

                // Zoom indicator (T-27) — zoom-arc-trigger-v2 §3 药丸 chip。
                // **常驻可见**（去掉 currentZoom > 1.05 的门）、iOS 黄描边。
                // 主触发：tap → ZoomArc 入场；drag (minimumDistance:0) → 无感衔接拖弧。
                // 前摄：灰显但保留 layout（不用 if 隐藏，避免底条跳动）。
                //
                // Issue #17 v5/v6 — 锁死水平居中（双保险）。
                // 原实现是 VStack { Spacer(); zoomChip }，VStack 的 intrinsic width = chip 宽度。
                // 开构图后 OverlayTransformableContainer 内的 PhotoOverlay/GuideOverlay/PoseOverlay
                // 会改变 previewArea ZStack 的内容布局上下文，导致 chip 的 VStack 不再精确居中
                // （被推右约 10%）。
                //
                // v6 双保险：
                //   1. .frame(maxWidth: .infinity) 让 VStack 占满父宽，chip 默认 .center
                //   2. .position(x: geo.size.width / 2, y: ...) 绝对定位，完全绕开任何父布局提议
                // 两重保险后，chip 的 center.x 永远 = geo.size.width / 2，开/关构图
                // 不可能再让它偏。
                //
                // DEBUG 日志：释出 chip 实际 frame，用户担心时看 Xcode console。
                ZStack {
                    zoomChip
                        .background(
                            GeometryReader { chipGeo in
                                Color.clear.preference(
                                    key: ZoomChipFramePreferenceKey.self,
                                    value: chipGeo.frame(in: .global)
                                )
                            }
                        )
                }
                .frame(maxWidth: .infinity)
                .position(x: geo.size.width / 2,
                          y: geo.size.height - 22)
                .onPreferenceChange(ZoomChipFramePreferenceKey.self) { frame in
                    #if DEBUG
                    let parentWidth = geo.size.width
                    let expected = parentWidth / 2
                    let actual = frame.midX
                    let drift = actual - expected
                    if abs(drift) > 1 {
                        print("[ZoomChip] ⚠️ drift=\(drift)pt actual.midX=\(actual) expected=\(expected) parentW=\(parentWidth) overlay=\(vm.selectedComposition != nil)")
                    } else {
                        print("[ZoomChip] ✅ centered midX=\(actual) parentW=\(parentWidth) overlay=\(vm.selectedComposition != nil)")
                    }
                    #endif
                }

                // Issue #11: overlay-adjust mode border highlight (yellow dashed) + toast.
                if vm.overlayAdjustMode {
                    Rectangle()
                        .strokeBorder(OverlayTokens.yellow.opacity(0.85),
                                      style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
                if vm.overlayAdjustToastVisible {
                    VStack {
                        Spacer()
                        Text(NSLocalizedString("overlay.adjust.toast",
                                               value: "调整蒙版中（点击屏幕退出）",
                                               comment: "Long-press entered overlay edit mode toast"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(OverlayTokens.warmWhite)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Color.black.opacity(0.7), in: Capsule())
                            .overlay(Capsule().stroke(OverlayTokens.yellow, lineWidth: 1))
                            .rotationEffect(orientation.orientation.textRotation)
                            .padding(.bottom, 80) // 避开底栏 + zoomChip
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }

                // Issue #19 v3 —【临时 / 调试】取景底图调整控件（调背景 / 调构图 切换 + 重置）。
                // 仅在选了取景底图时显示。用户要「边看边调」，所以放取景区（不藏进设置）。
                // 点「调背景图」→ backdropAdjustMode=true，双指缩放/拖动变背景图；再点「调构图」→ 回到调构图层。
                // 日后隐藏：本块全部标【临时/调试】，摘除时连同 VM backdrop* + 设置页一起删。
                if vm.previewBackdropImage != nil {
                    backdropAdjustControls
                }

                // Shutter flash 100ms
                if vm.showShutterFlash {
                    Color.white.ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                // Issue #15 — X 按钮已搬至外层 ZStack（见上方 ZoomArc 同层），
                // 这里不再放，避免在 GeometryReader 内层与 Overlay 一起被旋转 layout 影响。
            }
            .onAppear { vm.previewSize = geo.size }
            .onChange(of: geo.size) { newSize in vm.previewSize = newSize }
        }
        .ignoresSafeArea(edges: .top)
    }

    // MARK: - Bottom

    private var bottomBar: some View {
        VStack(spacing: 12) {
            // Issue #10 / zoom-arc-trigger-v2 (Bug fix build 1035):
            // ZoomArc 已从这里移到外层 ZStack overlay，不再占 VStack 垂直空间。
            BottomBar(
                vm: vm,
                onSwitchCamera: {
                    // 不再 try? 吞错 —— 之前静默吃 error 导致 build 1005/1006 切前后摄「看似没反应」时
                    // 无从诊断。现在走统一 alert 路径（vm.initError）。
                    Task {
                        do {
                            try await vm.camera.switchCamera()
                        } catch {
                            vm.initError = "\(error)"
                        }
                    }
                },
                onOpenSettings: { showSettings = true }
            )
        }
    }

    // MARK: - Zoom chip (zoom-arc-trigger-v2 §3 主触发)

    /// 药丸 chip：常驻显示当前 zoom。tap 召 ZoomArc；chip 上 drag 无感衔接拖弧。
    ///
    /// **手势隔离（为什么不会泄漏到 BottomBar / preview）**：
    /// 1. chip 是个 44×28pt Capsule，装在 `previewArea` 内部的 ZStack，物理上与 BottomBar
    ///    双 view 不重叠（BottomBar 是同层 VStack 的另一个子，不在 previewArea 范围内）。
    /// 2. 手势用 `.onTapGesture` + `.gesture(DragGesture(minimumDistance: 0))` 绪到 chip
    ///    本身的 view，不是父层 overlay——SwiftUI 只会在 chip 的 frame 内 hit-test。
    /// 3. DragGesture 一旦起手，SwiftUI 默认将该手势独占给 chip，后续手指移动
    ///    到 chip frame 之外（甚至到 BottomBar / preview 上方）**都仍由 chip 接收**，
    ///    不会传给下面的 BottomBar 按钮或 CameraPreview 的 tap-to-focus（SwiftUI 手势引擎
    ///    的 first-responder 会紧紧锁定到 minimumDistance 最小的那个赢家手势）。
    /// 4. `.onTapGesture` 和 `DragGesture(minimumDistance:0)` 同时挂在 chip 上：iOS 会在
    ///    第一个 touchDown 后看是否有位移 → 只听 touchDown+touchUp（无位移）走 tap；一旦
    ///    有位移走 drag。两者互斥，不会重复触发。
    /// 5. **不给 chip 加任何额外 overlay 热区**；chip frame 严格就是 Capsule 的 padding box
    ///    （~44×28pt），不会莫名拦截周围区域点击。
    private var zoomChip: some View {
        let isFront = vm.camera.position == .front
        let chipColor: Color = isFront
            ? OverlayTokens.warmWhite.opacity(0.35)   // 前摄灰显
            : OverlayTokens.warmWhite.opacity(0.9)
        let strokeColor: Color = isFront
            ? OverlayTokens.yellow.opacity(0.3)
            : OverlayTokens.yellow
        return Text(String(format: "%.1f×", vm.camera.currentZoom))
            .font(.caption.monospacedDigit().weight(.semibold))
            .foregroundStyle(chipColor)
            // Zoom-number rolling micro-transition (iOS 16+)
            .contentTransition(.numericText())
            .animation(.easeOut(duration: 0.12), value: vm.camera.currentZoom)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Color.black.opacity(0.55), in: Capsule())
            // When ZoomArc is active the chip outline thickens (hover-like micro effect)
            .overlay(Capsule().stroke(strokeColor, lineWidth: zoomArcCoordinator.forwardPan != nil ? 1.6 : 1))
            .animation(.easeOut(duration: 0.18), value: zoomArcCoordinator.forwardPan != nil)
            .contentShape(Capsule())
            // tap → 召唤（仅 chip frame 内响应）
            .onTapGesture {
                guard !isFront else { return }
                zoomArcCoordinator.activate()
            }
            // drag → 无感衔接拖弧。minimumDistance:0 让手指一落就可跨出 chip 拖弧；
            // SwiftUI 会锁定该手势到 chip，位移不泄漏到下面的 BottomBar / preview。
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !isFront else { return }
                        zoomArcCoordinator.publishPan(value)
                    }
                    .onEnded { _ in
                        guard !isFront else { return }
                        zoomArcCoordinator.endPan()
                    }
            )
            .allowsHitTesting(!isFront)
    }

    // MARK: - Backdrop adjust controls (Issue #19 v3 — 临时/调试)
    //
    // 【临时 / 调试】取景底图调整控件：一个「调背景图 / 调构图」切换胶囊 + 重置背景图。
    // 只在有 backdrop 时显示（调用点已包 if vm.previewBackdropImage != nil）。
    // 调背景模式开启时胶囊高亮（黄）+ 一行提示“双指缩放/拖动背景图”。
    // 日后隐藏：连同调用点一起包 #if DEBUG 或按需删除。
    private var backdropAdjustControls: some View {
        VStack {
            HStack {
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    // 主切换胶囊：调背景图 ↔ 调构图。
                    Button {
                        vm.toggleBackdropAdjustMode()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: vm.backdropAdjustMode
                                  ? "photo.fill"
                                  : "square.dashed")
                            Text(verbatim: vm.backdropAdjustMode
                                 ? (isEnglishLocale ? "Adjusting Backdrop" : "调背景图")
                                 : (isEnglishLocale ? "Adjust Composition" : "调构图"))
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(vm.backdropAdjustMode ? Color.black : OverlayTokens.warmWhite)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(
                            (vm.backdropAdjustMode ? OverlayTokens.yellow : Color.black.opacity(0.6)),
                            in: Capsule()
                        )
                        .overlay(Capsule().stroke(OverlayTokens.yellow, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    // 重置背景图（仅调背景模式下显示，避免调构图时误点）。
                    if vm.backdropAdjustMode {
                        Button {
                            vm.resetBackdropTransform()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.counterclockwise")
                                Text(verbatim: isEnglishLocale ? "Reset Backdrop" : "重置背景图")
                                    .font(.caption2.weight(.medium))
                            }
                            .foregroundStyle(OverlayTokens.warmWhite)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Color.black.opacity(0.55), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            // 调背景模式提示行（居中）。
            if vm.backdropAdjustMode {
                Text(verbatim: isEnglishLocale
                     ? "Pinch to scale / drag to move the backdrop"
                     : "双指缩放 / 拖动背景图")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(OverlayTokens.warmWhite)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.black.opacity(0.55), in: Capsule())
                    .padding(.top, 4)
            }
            Spacer()
        }
        .padding(.top, 60)      // 避开灵动岛 / 状态栏（preview 区 ignoresSafeArea(.top)）
        .padding(.trailing, 16)
        .padding(.leading, 16)
        // 只让按钮区可点，不拦住下面预览（VStack 本身靠 Spacer 撑顶，点击仅落在胶囊/提示上）。
        .transition(.opacity)
    }

    // MARK: - Helpers

        /// Derive whether the current locale is English from the SwiftUI environment.
    /// 原实现读 `Locale.current` 会绕过应用内开关，改读环境后随 LocalizationManager 同步。
    private var isEnglishLocale: Bool {
        envLocale.language.languageCode?.identifier == "en"
    }
}

// MARK: - Issue #17 v6 — ZoomChip 几何验证 PreferenceKey
//
// 采集 chip 的实际 global frame，与期望居中位置对比；DEBUG 编译下
// 打到 console，生产编译 #if DEBUG 自动剖除。
private struct ZoomChipFramePreferenceKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}
