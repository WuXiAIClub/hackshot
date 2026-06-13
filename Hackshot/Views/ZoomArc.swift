import SwiftUI
import UIKit
import CameraKit
import OverlayKit

/// Issue #10 — ZoomArc
///
/// 取代 #9 的 `ZoomDial`（药丸 + 半圆拨盘）：把弧形 zoom 控件**常驻**在预览底部，
/// 用户单指落在弧带热区上就能拖动 → 不再有"点按钮 → 进 sheet → 拖"的两步操作。
///
/// **几何**：
///   - 圆心位于屏幕水平中线，纵向落在控件视图底部往下 `radius - 24pt` 处
///     → 弧顶（12 点方向）刚好露出 24pt 高度。
///   - 弧角度范围：圆心起算左右各 ±50°（共 100° 圆心角）。
///   - 半径：竖屏 180pt / 横屏 140pt（横屏底部空间窄，沿用 Open Question #4 的拍板）。
///
/// **刻度**：
///   - 主刻度（带数字、可 tap）：0.5× / 1× / 2× / 5×，按设备 [min, max] 过滤；
///     首尾用 loZoom / hiZoom 补端点（去重）。
///   - 副刻度：每 0.1× 一档，自动避让主刻度 ±0.05 邻域。
///
/// **手势**：
///   - 单指拖动弧线 → 改 zoom（沿弧切向，使用对数映射）。
///   - tap 主刻度数字 → `rampZoom(to:)` 0.25s 平滑过渡。
///   - 双击弧线 → reset 1×。
///   - 整数倍率 ±0.05 邻域吸附 + selection haptic。
///
/// **可见性 / 边界**（zoom-arc-trigger-v2 §3 hidden 二态机）：
///   - 默认 `.hidden`（α=0，不响应任何手势）。
///   - CameraView 的药丸 chip tap → `coordinator.activate()` → 本 view `.onChange`
///     → 切到 `.active`（spring 入场）。
///   - chip 上直接 drag → `coordinator.publishPan(value)` → 本 view `.onChange`
///     → activate + 同一套 `processDragValue` 处理（无感衔接）。
///   - release 后 1.0s 无操作 → 自动回 `.hidden`（淡出 0.18s）。
///   - 前摄（min==max==1）→ 整体隐藏。
///   - **不**接管预览区双指 pinch / 双击（仍归构图蒙版）。
///
/// 对数映射 / 整数吸附 / haptic 逻辑沿用旧 ZoomDial.swift。
struct ZoomArc: View {
    @ObservedObject var camera: CameraController
    let orientation: PhysicalOrientation
    /// 跨 view 召唤 + drag 转发通道（CameraView 药丸 chip → 触发）。
    @ObservedObject var coordinator: ZoomArcCoordinator

    /// zoom-arc-trigger-v2 §3 — hidden 二态机；取代旧的 isActive: Bool。
    private enum ArcState {
        case hidden    // α=0，不响应任何手势
        case active    // α=1，全可交互
    }
    @State private var state: ArcState = .hidden
    @State private var fadeTask: Task<Void, Never>? = nil

    /// 拖拽起点的 zoom（log 空间）。
    @State private var dragStartLogZoom: Double? = nil
    /// 最近一次触发 haptic 的整数倍率，防止抖动重复触发。
    @State private var lastSnappedInt: Int? = nil

    private let selectionFeedback = UISelectionFeedbackGenerator()
    // Issue #11 — haptic trio
    private let impactRigid = UIImpactFeedbackGenerator(style: .rigid)   // 1.0× 关键档吸附
    private let impactLight = UIImpactFeedbackGenerator(style: .light)   // chip tap 召唤
    /// 1.0× 吸附防抖：true = 已在 1× 区间内（避免抖发）。
    @State private var inOneXSnap: Bool = false

    // MARK: - Geometry

    /// 横屏 140 / 竖屏 180（Issue #10 Open Question #4 拍板）。
    private var arcRadius: CGFloat { orientation.isLandscape ? 140 : 180 }
    /// 弧角度范围（rad）：从 12 点起算 ±halfArc。
    private let halfArc: Double = 50.0 * .pi / 180.0
    /// 弧顶露出控件视图上方的高度（pt）。
    private let arcVisibleHeight: CGFloat = 60
    /// 热区沿弧向外延伸（pt）。
    private let hitBand: CGFloat = 18
    /// 控件视图总高度（仅装弧顶 + 数字标签 + 热区）。
    private var viewHeight: CGFloat { arcVisibleHeight + 24 }

    // MARK: - Range / ticks

    /// clamp 范围（与 CameraController.maxZoom 保持一致，硬上限 5×）。
    private var loZoom: CGFloat { max(0.5, camera.minZoom) }
    private var hiZoom: CGFloat { min(5.0, camera.maxZoom) }
    private var logRange: Double { log(Double(hiZoom)) - log(Double(loZoom)) }

    /// 主刻度：0.5 / 1 / 2 / 5（Open Question #1：不加 3×）；
    /// 端点用 loZoom / hiZoom 兜底，去重。
    private var availableMajor: [CGFloat] {
        var raw: [CGFloat] = [loZoom]
        for v in [CGFloat(0.5), 1.0, 2.0] where v > loZoom + 0.001 && v < hiZoom - 0.001 {
            raw.append(v)
        }
        raw.append(hiZoom)
        var dedup: [CGFloat] = []
        for v in raw where dedup.allSatisfy({ abs($0 - v) > 0.05 }) {
            dedup.append(v)
        }
        return dedup.sorted()
    }

    /// 副刻度：每 0.1× 一档，避让主刻度 ±0.04 邻域。
    private var minorTicks: [CGFloat] {
        let majors = availableMajor
        var out: [CGFloat] = []
        var v = (loZoom * 10).rounded() / 10.0
        while v <= hiZoom + 0.001 {
            if majors.allSatisfy({ abs($0 - v) > 0.04 }) {
                out.append(v)
            }
            v += 0.1
        }
        return out
    }

    var body: some View {
        // 前摄（min==max==1）→ 整体隐藏 + 不占布局空间。
        if availableMajor.count <= 1 {
            EmptyView()
        } else {
            arcView
                // Issue #14 — 横屏切回竖屏后 ZoomArc 偏位回归。
                // 根因：`arcView` 内部 `GeometryReader` 会缓存上一轮布局的 size，
                //   `arcRadius` 随 orientation 变化后 GeometryReader 某些场景不会立刻重
                //   发布新 size，导致 `center.x = geo.size.width/2`、`center.y = geo.size.height
                //   + arcRadius - arcVisibleHeight` 使用旧宁/旧半径混合 → 弧、刻度、
                //   点击热区 、focal label 位置都偏位。
                // Issue #17 — #14 同根 P0 升级：构图放出瞬间（无旋转）ZoomArc 立即偏到屏
                //   幕中下。根因更深：原先 `.frame(height:).frame(maxWidth:)` 在 arcView
                //   **之外**应用，等于 GeometryReader 直接继承父 ZStack 提议的尺寸（≈ 全屏
                //   高度），`center.y = geo.size.height + arcRadius - arcVisibleHeight` 把
                //   圆心算到屏幕下方几百 pt 处 → 弧顶落在屏幕中下区域。平时看似正常仅因为
                //   父 ZStack 内容稳定；构图启用时 `ClearOverlayButton` 加入 ZStack，触发
                //   重新布局，GeometryReader 的提议尺寸瞬时变化，所有几何全飘。
                // 修复（Issue #17）：
                //   1) 把 `.frame(height: viewHeight).frame(maxWidth: .infinity)` 搬进
                //      arcView **内部**（GeometryReader 外面），让 GeometryReader 提议的
                //      尺寸**永远**是 `(parentWidth, viewHeight)`，与父 ZStack 内容无关。
                //   2) `center.y` 改用常量 `viewHeight`（与 frame 高度一致），彻底脱离
                //      `geo.size.height`，杜绝 parent layout 影响。
                //   3) `.id(orientation)` + `.id(coordinator.activateRequest)` 兜底重算
                //      （后者保证 overlay 开关瞬间也强制刷新 GeometryReader）。
                .id(orientation)
                .opacity(state == .active ? 1.0 : 0.0)
                .allowsHitTesting(state == .active)
                // More graceful exit (0.18 → 0.25s easeOut); entry spring lives in activate()
                .animation(.easeOut(duration: 0.25), value: state)
                .animation(.easeOut(duration: 0.15), value: camera.currentZoom)
                // zoom-arc-trigger-v2 §3 — 药丸 chip tap → coordinator.activate()
                .onChange(of: coordinator.activateRequest) { _ in
                    // Issue #11 — chip tap fires a light impact (replaces hidden→active selection, avoids double-fire)
                    impactLight.impactOccurred()
                    activate(playEntranceHaptic: false)
                }
                // zoom-arc-trigger-v2 §3 — 药丸 chip 上 drag → 同一套 processDragValue。
                // forwardPan 非 nil → activate + 处理；nil → 视为 onEnded reset。
                .onChange(of: coordinator.forwardPan) { value in
                    if let v = value {
                        activate()
                        processDragValue(v)
                    } else {
                        endDrag()
                    }
                }
        }
    }

    // MARK: - Arc view

    private var arcView: some View {
        // Issue #17 — frame **包**住 GeometryReader（不是外面），强制提议尺寸 = (w, viewHeight)。
        //   width 仍来自父 frame(maxWidth: .infinity)，但高度被锁成 viewHeight，
        //   `center.y` 直接用常量，不再依赖 geo.size.height。父 ZStack 加入 / 移除
        //   ClearOverlayButton 不再能影响 arc 几何。
        GeometryReader { geo in
            // 圆心：水平中线，纵向落在视图底部往下 (radius - arcVisibleHeight)；
            // 这样弧顶 (center.y - radius) 落在视图底部往上 arcVisibleHeight 处 = 视图内 24pt。
            // center.y 用常量 viewHeight（== 外层 .frame(height:) 强制值），不读 geo.size.height。
            let center = CGPoint(
                x: geo.size.width / 2,
                y: viewHeight + arcRadius - arcVisibleHeight
            )
            // Issue #17 v3 — DEBUG：打印 geo.size 与 center.x，验证 overlay 开/关时
            //   ZoomArc 的水平中心是否稳定（应 == geo.size.width / 2，且 geo.size.width
            //   == 屏幕宽度，不被外层 ClearOverlayButton 干扰）。release 编译会被去除。
            #if DEBUG
            let _ = print("[ZoomArc] geo=\(geo.size) center.x=\(center.x)")
            #endif
            ZStack {
                arcCanvas(center: center, size: geo.size)
                // 透明热区 — 拖动 + 双击弧线 reset 1×
                hitArea(center: center, size: geo.size)
                // 主刻度 tap 跳转：每个数字位置上面盖一个隐形 Button。
                majorTapTargets(center: center)
                // Issue #11 — equivalent focal length label below the 12-o'clock indicator.
                focalLengthLabel(center: center)
            }
        }
        .frame(height: viewHeight)
        .frame(maxWidth: .infinity)
        // Issue #17 兜底：overlay 开关瞬间强制重建 GeometryReader（防 SwiftUI cached layout）。
        .id("zoomarc-geo")
    }

    private func arcCanvas(center: CGPoint, size: CGSize) -> some View {
        Canvas { ctx, _ in
            let r = arcRadius

            // 弧底线 — 仅 ±halfArc 范围。
            // SwiftUI 角度：0° = +X 方向，顺时针为正（屏幕坐标 y 向下）。
            // 12 点方向 = 270° (= -90°)。±halfArc 在 270° 两侧。
            let startDeg = 270.0 - halfArc * 180.0 / .pi
            let endDeg = 270.0 + halfArc * 180.0 / .pi
            var arcPath = Path()
            arcPath.addArc(center: center,
                           radius: r,
                           startAngle: .degrees(startDeg),
                           endAngle: .degrees(endDeg),
                           clockwise: false)
            ctx.stroke(arcPath,
                       with: .color(.white.opacity(0.55)),
                       lineWidth: 1.2)

            // Minor ticks — opacity falls off away from 12 o'clock (fading edge, focus center)
            for v in minorTicks {
                let local = localAngleForZoom(v) + dialAngle
                // local ∈ [-halfArc, +halfArc]；|local|/halfArc 越大越淡（0.55 → 0.18）
                let edgeT = min(1.0, abs(local) / halfArc)
                let alpha = 0.55 - 0.37 * edgeT
                drawTick(ctx: ctx, center: center, radius: r,
                         localAngle: local,
                         length: 4, width: 0.8,
                         color: .white.opacity(alpha))
            }

            // 主刻度 + 数字标签
            for v in availableMajor {
                let local = localAngleForZoom(v) + dialAngle
                let isCurrent = abs(camera.currentZoom - v) < 0.05
                drawTick(ctx: ctx, center: center, radius: r,
                         localAngle: local,
                         length: 9, width: 1.6,
                         color: isCurrent ? OverlayTokens.yellow : .white.opacity(0.95))
                drawLabel(ctx: ctx, center: center, radius: r + 16,
                          localAngle: local,
                          text: majorLabel(v),
                          color: isCurrent ? OverlayTokens.yellow : .white.opacity(0.95))
            }

            // 12 点指针 — 高亮当前位
            let p0 = CGPoint(x: center.x, y: center.y - r - 4)
            let p1 = CGPoint(x: center.x, y: center.y - r + 8)
            var ptr = Path()
            ptr.move(to: p0)
            ptr.addLine(to: p1)
            ctx.stroke(ptr, with: .color(OverlayTokens.yellow), lineWidth: 2)
        }
        .allowsHitTesting(false)
    }

    /// 透明可拖动热区：取 ±halfArc 圆弧 ±hitBand 的环带。
    @ViewBuilder
    private func hitArea(center: CGPoint, size: CGSize) -> some View {
        ArcBand(center: center,
                radius: arcRadius,
                halfArc: halfArc,
                bandHalfWidth: hitBand)
            .fill(Color.white.opacity(0.001)) // 几乎透明但参与 hit test
            .contentShape(ArcBand(center: center,
                                  radius: arcRadius,
                                  halfArc: halfArc,
                                  bandHalfWidth: hitBand))
            .gesture(dragGesture)
            // 双击弧线 → reset 1×。与预览区双击 reset 蒙版的形态一致。
            .onTapGesture(count: 2) {
                activate()
                camera.rampZoom(to: 1.0)
                selectionFeedback.selectionChanged()
            }
            // 单击热区（非主刻度区域）仅激活淡入。
            // 主刻度跳转由 majorTapTargets 单独处理（隐形 Button）。
            .onTapGesture(count: 1) {
                activate()
            }
    }

    // MARK: - Focal length label (Issue #11)

    /// 丢在 12 点指针下方，用 caption2 10pt 显示当前等效 35mm 焦距（整数）。
    /// 位置：圈心正上方，用 arcRadius - 14 让它落在指针下面、主刻度上面。
    @ViewBuilder
    private func focalLengthLabel(center: CGPoint) -> some View {
        let mm = equivalentFocalLength()
        let pt = CGPoint(x: center.x, y: center.y - arcRadius + 14)
        Text("\(mm)mm")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(.white.opacity(0.85))
            .position(pt)
            .allowsHitTesting(false)
    }

    /// FOV 反算 → 当前 zoom 缩放。读不到 FOV 时 fallback 主摄 24mm 基准。
    /// 公式：
    ///   baseEquiv35mm = 36 / (2 * tan(FOV/2))
    ///   actual        = baseEquiv35mm * currentZoom / baseZoom
    /// AVFoundation 的 videoFieldOfView 水平 FOV 是在 baseZoom (=1.0) 下量的，
    /// 所以 baseZoom 定为 1.0，直接乘 currentZoom 即可。
    private func equivalentFocalLength() -> Int {
        let z = max(0.01, Double(camera.currentZoom))
        let base: Double
        if let fov = camera.horizontalFieldOfView, fov > 0 {
            let half = Double(fov) * 0.5 * .pi / 180.0
            let t = tan(half)
            base = (t > 0) ? (36.0 / (2.0 * t)) : 24.0
        } else {
            // fallback：iPhone 主摄 24mm 基准
            base = 24.0
        }
        let mm = base * z
        return max(1, Int(mm.rounded()))
    }

    // MARK: - Major tick tap targets

    /// 在每个主刻度数字位置摆一个 36×36pt 的隐形 Button → tap 跳转。
    /// 主刻度随 dialAngle 转动，位置也随之实时更新。
    @ViewBuilder
    private func majorTapTargets(center: CGPoint) -> some View {
        ForEach(availableMajor, id: \.self) { v in
            let local = localAngleForZoom(v) + dialAngle
            // 只为可见范围内的刻度释放 tap target
            if local >= -halfArc - 0.01 && local <= halfArc + 0.01 {
                let dx = sin(local)
                let dy = -cos(local)
                let r = arcRadius + 16
                let pt = CGPoint(x: center.x + dx * r, y: center.y + dy * r)
                Button {
                    activate()
                    camera.rampZoom(to: v)
                    selectionFeedback.selectionChanged()
                } label: {
                    Color.white.opacity(0.001)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .position(pt)
            }
        }
    }

    // MARK: - Drag

    /// "圆盘"旋转角（rad）；与旧 ZoomDial 一致：dialAngle = -localAngleForZoom(currentZoom)
    /// 即让当前 zoom 的刻度落在 12 点。本设计中我们用它来反向旋转所有刻度。
    /// （视觉上：当前 zoom 的刻度始终在 12 点指针下方；其他刻度从两侧滑过。）
    private var dialAngle: Double {
        -localAngleForZoom(camera.currentZoom)
    }

    /// 每个刻度在"圆盘本地坐标系"中的角度（rad，0 = 12 点方向，正值 = 顺时针 = 右）。
    /// 对数映射：t=0 → -halfArc（左/小），t=1 → +halfArc（右/大）。
    private func localAngleForZoom(_ z: CGFloat) -> Double {
        let llo = log(Double(loZoom))
        let lhi = log(Double(hiZoom))
        let lz = log(Double(max(z, 0.01)))
        let t = (lz - llo) / max(lhi - llo, 0.0001)
        return -halfArc + t * (2 * halfArc)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in processDragValue(value) }
            .onEnded { _ in endDrag() }
    }

    /// 共享拖拽处理：弧带内部 dragGesture **和** 外部药丸 chip
    /// （coordinator.forwardPan）都走这条路径，保证无感衔接。
    private func processDragValue(_ value: DragGesture.Value) {
        if dragStartLogZoom == nil {
            dragStartLogZoom = log(Double(camera.currentZoom))
            selectionFeedback.prepare()
            lastSnappedInt = nil
            activate()
        }
        // 水平位移映射成沿弧的角度增量。
        // 1pt 横向 ≈ 1/r rad（弧长 ≈ r * dθ）。
        // 右拨 = zoom 增大（iOS 原生方向，用户实测为准）。
        let dx = Double(value.translation.width)

        // Issue #11 — velocity-sensitive nonlinear mapping.
        // predictedEndTranslation - translation ≈ 剩余惯性距离，可推断瞬时速度量级。
        // 慢速（<200pt/s）：线性 1.0×（精细微调）
        // 中速（200-800pt/s）：线性 1.0×
        // 快速（>800pt/s）：放大到 1.6×（大幅快变）
        let predDx = Double(value.predictedEndTranslation.width)
        let velocityProxy = abs(predDx - dx) * 4.0  // 经验系数 → 近似 pt/s
        let speedGain: Double = {
            if velocityProxy < 200 { return 1.0 }
            if velocityProxy > 800 { return 1.6 }
            let t = (velocityProxy - 200) / 600
            return 1.0 + 0.6 * t
        }()
        let dAngle = dx / Double(arcRadius) * speedGain
        let base = dragStartLogZoom ?? log(Double(camera.currentZoom))
        let llo = log(Double(loZoom))
        let lhi = log(Double(hiZoom))
        // dialAngle 减小 δ → t 增加 δ/(2*halfArc) → logZoom 增加 δ/(2*halfArc)*logRange。
        let dLog = -dAngle / (2 * halfArc) * logRange
        var newLog = base + dLog
        // Issue #11 — rubber-band boundary: out-of-range uses a decay factor; endDrag springs back.
        let rubberResist: Double = 0.55
        if newLog < llo {
            let over = llo - newLog
            newLog = llo - over * rubberResist
        } else if newLog > lhi {
            let over = newLog - lhi
            newLog = lhi + over * rubberResist
        }
        var target = CGFloat(exp(newLog))

        // 整数倍率吸附 + haptic（±0.05）。
        // Issue #11:
        //   - 跨整数倍率（0.5/1/2/3/4/5/6/7/8）→ selection
        //   - 吸附到 1.0× 关键档 → rigid impact（强反馈，inOneXSnap 防抖跨越才发）
        let rounded = target.rounded()
        if rounded >= 1 && abs(target - rounded) < 0.05 {
            let snappedInt = Int(rounded)
            if lastSnappedInt != snappedInt {
                if snappedInt == 1 {
                    // 跨入 1.0× 吸附区：rigid 强反馈，flag 防抖。
                    if !inOneXSnap {
                        impactRigid.impactOccurred()
                        inOneXSnap = true
                    }
                } else {
                    selectionFeedback.selectionChanged()
                }
                lastSnappedInt = snappedInt
            }
            if snappedInt != 1 { inOneXSnap = false }
            target = rounded
        } else if abs(target - 0.5) < 0.03 {
            // 0.5× 也算整数（按 spec 列入跨档清单），跨越才发。
            if lastSnappedInt != 0 {
                selectionFeedback.selectionChanged()
                lastSnappedInt = 0
            }
            inOneXSnap = false
            target = 0.5
        } else {
            lastSnappedInt = nil
            inOneXSnap = false
        }

        camera.setZoomImmediate(target)
        scheduleFade()
    }

    private func endDrag() {
        dragStartLogZoom = nil
        lastSnappedInt = nil
        // Issue #11 — rubber-band rebound: spring back to the boundary when out of range.
        let cur = camera.currentZoom
        if cur < loZoom || cur > hiZoom {
            let snap = min(max(cur, loZoom), hiZoom)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                camera.rampZoom(to: snap)
            }
        }
        scheduleFade()
    }

    // MARK: - Activation / fade

    private func activate(playEntranceHaptic: Bool = true) {
        // Issue #11 — dial reveal (hidden → active) light selection
        let wasHidden = (state == .hidden)
        // Bouncier entry (response 0.22 → 0.18 / damping 0.85 → 0.78)
        withAnimation(.spring(response: 0.18, dampingFraction: 0.78)) {
            state = .active
        }
        if wasHidden && playEntranceHaptic {
            selectionFeedback.selectionChanged()
        }
        selectionFeedback.prepare()
        impactRigid.prepare()
        impactLight.prepare()
        scheduleFade()
    }

    /// zoom-arc-trigger-v2 §3 — idle 1.0s 后自动 hidden（淡出 0.18s）。
    private func scheduleFade() {
        fadeTask?.cancel()
        fadeTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.18)) {
                    state = .hidden
                }
            }
        }
    }

    // MARK: - Drawing helpers

    private func drawTick(ctx: GraphicsContext,
                          center: CGPoint,
                          radius: CGFloat,
                          localAngle: Double,
                          length: CGFloat,
                          width: CGFloat,
                          color: Color) {
        guard localAngle >= -halfArc - 0.01 && localAngle <= halfArc + 0.01 else { return }
        // 12 点方向 (0,-1)，顺时针旋转 localAngle：
        let dx = sin(localAngle)
        let dy = -cos(localAngle)
        let outer = CGPoint(x: center.x + dx * radius,
                            y: center.y + dy * radius)
        let inner = CGPoint(x: center.x + dx * (radius - length),
                            y: center.y + dy * (radius - length))
        var p = Path()
        p.move(to: outer)
        p.addLine(to: inner)
        ctx.stroke(p, with: .color(color), lineWidth: width)
    }

    private func drawLabel(ctx: GraphicsContext,
                           center: CGPoint,
                           radius: CGFloat,
                           localAngle: Double,
                           text: String,
                           color: Color) {
        guard localAngle >= -halfArc - 0.01 && localAngle <= halfArc + 0.01 else { return }
        let dx = sin(localAngle)
        let dy = -cos(localAngle)
        let pt = CGPoint(x: center.x + dx * radius,
                         y: center.y + dy * radius)
        let txt = Text(text)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundColor(color)
        ctx.draw(txt, at: pt, anchor: .center)
    }

    private func majorLabel(_ v: CGFloat) -> String {
        if abs(v - 0.5) < 0.05 { return ".5" }
        if abs(v - v.rounded()) < 0.05 { return "\(Int(v.rounded()))×" }
        return String(format: "%.1f×", v)
    }
}

// MARK: - Hit-band shape

/// 弧形热区：圆心 `center`，半径 `radius`，半角 `halfArc`，
/// 沿弧向外/向内各 `bandHalfWidth` 的环带（仅 ±halfArc 范围）。
private struct ArcBand: Shape {
    let center: CGPoint
    let radius: CGFloat
    let halfArc: Double          // rad
    let bandHalfWidth: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let rOuter = radius + bandHalfWidth
        let rInner = max(radius - bandHalfWidth, 1)
        // 12 点 = 270°，±halfArc 两侧。
        let startDeg = 270.0 - halfArc * 180.0 / .pi
        let endDeg = 270.0 + halfArc * 180.0 / .pi
        // 外弧（顺时针），再回到内弧（逆时针）。
        p.addArc(center: center, radius: rOuter,
                 startAngle: .degrees(startDeg),
                 endAngle: .degrees(endDeg),
                 clockwise: false)
        p.addArc(center: center, radius: rInner,
                 startAngle: .degrees(endDeg),
                 endAngle: .degrees(startDeg),
                 clockwise: true)
        p.closeSubpath()
        return p
    }
}

#Preview {
    ZoomArc(camera: CameraController(),
            orientation: .portrait,
            coordinator: ZoomArcCoordinator())
        .preferredColorScheme(.dark)
        .padding()
        .background(Color.gray)
}
