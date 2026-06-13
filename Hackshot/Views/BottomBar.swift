import SwiftUI
import OverlayKit
import UIKit

/// 底栏 5 按钮布局（feat/ui-cleanup-picker-clear-bottombar，build 1051）：
///   v3-v4: [构图][相册] · 快门 · [翻摄][设置]
///   v5 (build 1061, Issue #16 / product note 6150):
///     [构图][翻摄] · 快门 · [相册][设置]
///     —— slot 2 / slot 4 仅交换代码顺序，布局参数零改动。
///
/// 历史演进：
/// - v1: 5 按钮（构图 / 蒙版 / 快门 / 清空 / 相册）+ TopToolbar 浮顶 2 按钮（翻摄 / 设置）。
/// - v2（feat/privacy-url-fix-and-toolbar-to-bottom）：TopToolbar 整个并入底栏 → 7 按钮
///   （构图 / 蒙版 / 翻摄 / 快门 / 清空 / 相册 / 设置），iOS 原生 3+1+3 布局。
/// - v3（build 1051）：精简为 5 按钮：
///     - **蒙版按钮删除** —— PhotosPicker 调用链整体下线，maskPickerItem state / loadMaskImage helper 一并删除。
///       `vm.setUserImage` / `vm.userImage` 模型层保留，待 picker 接入时再复用。
///     - **清空按钮删除** —— 移到预览区右下角浮层（见 CameraView.clearFloatingButton），
///       默认隐藏，有 overlay 时才出现，tap 后自清空 + 自隐藏。
///   顺序按 iOS 系统相机审美：左辅助 [构图][相册]、中央快门、右相机/设置 [翻摄][设置]。
///
/// - v4（build 1052 / feat/mask-into-composition-picker）：
///     蒙版以"自定义"category tab 形式合并回 CompositionPicker（spec: mask-merge-spec.md 方案 A）。
///     PhotosPicker 宿主在 CameraView，loadMaskImage 也在 CameraView。BottomBar **仍保持 5 按钮**，
///     本文件无功能改动，仅文档同步。
///
/// 按钮说明：
///   - 构图: 打开 CompositionPicker（vm.togglePicker）
///   - 相册: 跳系统相册 App（photos-redirect://）
///   - 快门: vm.takePhoto()
///   - 翻摄: 前 / 后摄切换（onSwitchCamera 回调）
///   - 设置: 打开 SettingsView sheet（onOpenSettings 回调）
struct BottomBar: View {
    @ObservedObject var vm: CameraViewModel

    /// 翻摄回调（由 CameraView 注入，内部异步调 vm.camera.switchCamera()）。
    let onSwitchCamera: () -> Void
    /// 设置回调（由 CameraView 控制 showSettings sheet）。
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            // ============ 左辅助 ============
            // 1. 构图
            barButton(titleKey: "button.compose",
                      systemImage: "square.grid.2x2",
                      isOn: vm.selectedComposition != nil) {
                vm.togglePicker()
            }
            Spacer(minLength: 0)

            // 2. 翻摄（Issue #16 — product note 6150：与原 slot 4 “相册”交换）
            barButton(titleKey: "toolbar.switch_camera",
                      systemImage: "arrow.triangle.2.circlepath.camera",
                      isOn: false) {
                onSwitchCamera()
            }
            Spacer(minLength: 0)

            // ============ 中央快门 ============
            Button(action: { Task { await vm.takePhoto() } }) {
                ZStack {
                    Circle()
                        .stroke(OverlayTokens.warmWhite, lineWidth: 2)
                        .frame(width: 72, height: 72)
                    Circle()
                        .fill(OverlayTokens.warmWhite)
                        .frame(width: 58, height: 58)
                }
            }
            .accessibilityLabel(Text("button.shutter"))
            Spacer(minLength: 0)

            // ============ 右相机/设置 ============
            // 4. 相册（Issue #16 — product note 6150：与原 slot 2 “翻摄”交换）
            barButton(titleKey: "button.gallery",
                      systemImage: "photo.stack",
                      isOn: false) {
                openSystemPhotosApp()
            }
            Spacer(minLength: 0)

            // 5. 设置
            barButton(titleKey: "settings.title",
                      systemImage: "gearshape",
                      isOn: false) {
                onOpenSettings()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Helpers

    @ViewBuilder
    private func barButton(titleKey: LocalizedStringKey,
                           systemImage: String,
                           isOn: Bool,
                           isDisabled: Bool = false,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            barLabel(titleKey: titleKey, systemImage: systemImage, isOn: isOn)
        }
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1.0)
    }

    private func barLabel(titleKey: LocalizedStringKey,
                          systemImage: String,
                          isOn: Bool) -> some View {
        VStack(spacing: 2) {
            Image(systemName: systemImage)
                .font(.system(size: 20))
                .foregroundStyle(isOn ? OverlayTokens.gold : OverlayTokens.warmWhite)
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(isOn ? 0.12 : 0.06), in: Circle())
            Text(titleKey)
                .font(.caption2)
                .foregroundStyle(OverlayTokens.warmWhite.opacity(0.75))
                .lineLimit(1)
        }
    }

    /// 跳系统相册 App。photos-redirect:// 是 iOS 系统级 scheme（不需要 Info.plist 申报）。
    private func openSystemPhotosApp() {
        if let url = URL(string: "photos-redirect://") {
            UIApplication.shared.open(url)
        }
    }
}
