//
//  SettingsView.swift
//  Hackshot
//
//  In-app settings panel (rewritten from the prior iteration).
//
//  分区（按 55 的结构，但语言改为二态）：
//    1. 界面语言 / Language     (中文 / English — 无"跟随系统"，PM 决策)
//    2. 关于                    (App 版本 + 隐私政策链接)
//
//  Issue #6：移除"构图辅助线"开关（死开关，无消费方）。同时迁移用户旧 UserDefaults。
//  Issue #7：移除"拍照后保存到相册"开关（死开关，从未被拍照路径读取）；旧 AppStorage
//           已在 HackshotApp.init 一次性 removeObject。
//  Issue #8：移除关于页中的 Bundle ID 显示行（用户无感知信息，徒增干扰）。
//
//  存储：每项 @AppStorage 独立持久化；LocalizationManager 通过 init 同 key 读，
//  双向：用户在 Settings 里改 → AppStorage 写 → LocalizationManager.current 也改
//  （通过 onChange 同步），整个 SwiftUI 树重新评估 .environment(\.locale, ...)。
//

import SwiftUI
import PhotosUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var locale: LocalizationManager

    /// Issue #19 —【临时 / 调试】设取景底图需要回写 VM。从 CameraView 传入同一 vm 实例。
    @ObservedObject var vm: CameraViewModel

    @AppStorage(AppLanguage.storageKey) private var appLanguageRaw: String = AppLanguage.zhHans.rawValue

    @State private var showLanguageToast: Bool = false

    /// Issue #19 —【临时 / 调试】取景底图专用 PhotosPicker 状态（与构图蒙版选图互不干扰）。
    @State private var backdropPickerItem: PhotosPickerItem? = nil
    @State private var showBackdropPicker: Bool = false

    private let privacyURL = URL(string: "https://www.miaoshot.com/privacy")!

    var body: some View {
        NavigationStack {
            List {
                languageSection
                aboutSection
                debugBackdropSection
            }
            .navigationTitle(Text("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: { dismiss() }) {
                        Text("settings.done")
                    }
                }
            }
            // Issue #19 —【临时 / 调试】取景底图 PhotosPicker。选中 → 载图 → vm.setPreviewBackdrop → 关设置回取景。
            .photosPicker(isPresented: $showBackdropPicker,
                          selection: $backdropPickerItem,
                          matching: .images,
                          photoLibrary: .shared())
            .onChange(of: backdropPickerItem) { newItem in
                Task { await loadBackdropImage(from: newItem) }
            }
            .overlay(alignment: .bottom) {
                if showLanguageToast {
                    languageToast
                        .padding(.bottom, 40)
                        .transition(.opacity)
                }
            }
        }
        // 当 AppStorage 由 SettingsView 改时，把变更推给 LocalizationManager
        // （manager.current 是 source-of-truth，但 AppStorage 是持久层）。
        // iOS 16 兼容写法（单参数闭包）。`onChange(of:initial:_:)` 双参数版本要求 iOS 17。
        .onChange(of: appLanguageRaw) { newRaw in
            if let lang = AppLanguage(rawValue: newRaw), lang != locale.current {
                locale.current = lang
            }
        }
    }

    // MARK: - Language

    private var languageSection: some View {
        Section {
            ForEach(AppLanguage.allCases) { lang in
                Button {
                    let prev = appLanguageRaw
                    appLanguageRaw = lang.rawValue
                    locale.current = lang
                    if prev != lang.rawValue {
                        flashLanguageToast()
                    }
                } label: {
                    HStack {
                        // verbatim：保证"中文/English"按本身字面显示，不被当前 locale 影响。
                        Text(verbatim: lang.displayLabel)
                        Spacer()
                        if appLanguageRaw == lang.rawValue {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.tint)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("settings.section.language")
        } footer: {
            Text("settings.section.language.footer")
        }
    }

    private func flashLanguageToast() {
        withAnimation { showLanguageToast = true }
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run { withAnimation { showLanguageToast = false } }
        }
    }

    private var languageToast: some View {
        Text(locale.isEnglish ? "Switched to English" : "已切换到中文")
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.black.opacity(0.75), in: Capsule())
            .foregroundStyle(.white)
    }

    // MARK: - About

    private var aboutSection: some View {
        Section {
            HStack {
                Text("settings.about.version")
                Spacer()
                Text(verbatim: appVersionString)
                    .foregroundStyle(.secondary)
            }
            Link(destination: privacyURL) {
                HStack {
                    Text("settings.about.privacy")
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("settings.section.about")
        }
    }

    private var appVersionString: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(v) (\(b))"
    }

    // MARK: - Debug: preview backdrop (Issue #19 — 临时/调试用)
    //
    // 【临时 / 调试】模拟器取景黑屏时，挑一张图当取景底盖住黑屏，便于截商店图 / 演示图。
    // 选中后图以不透明、aspect-fill 铺满预览区，构图引导线照常叠其上。
    // 日后摘除：删本 section + .photosPicker + loadBackdropImage + VM 的 previewBackdropImage 即可。
    // （如需仅 DEBUG 可见，将本 section 调用处 + render 块包 #if DEBUG。本次按需求保留明文按钮，
    //   仅用文案 + 注释标明临时，便于真机也能调。）
    private var debugBackdropSection: some View {
        Section {
            Button {
                showBackdropPicker = true
            } label: {
                Label {
                    Text(verbatim: locale.isEnglish
                         ? "Set Preview Backdrop (Debug)"
                         : "选图当取景底（临时/调试）")
                } icon: {
                    Image(systemName: "photo.on.rectangle.angled")
                }
            }

            if vm.previewBackdropImage != nil {
                Button(role: .destructive) {
                    vm.clearPreviewBackdrop()
                } label: {
                    Label {
                        Text(verbatim: locale.isEnglish
                             ? "Clear Backdrop (Restore Camera)"
                             : "清除取景底（恢复相机）")
                    } icon: {
                        Image(systemName: "camera.fill")
                    }
                }
            }
        } header: {
            Text(verbatim: locale.isEnglish ? "Debug" : "调试")
        } footer: {
            Text(verbatim: locale.isEnglish
                 ? "Temporary tool. Picks an opaque image to cover the camera preview (e.g. on Simulator) so you can capture store screenshots with overlays. Does not affect the composition mask."
                 : "临时调试用。选一张不透明图盖住相机预览（例如模拟器黑屏时），方便连同构图引导线截商店图。不影响构图蒙版功能。")
        }
    }

    /// Issue #19 —【临时 / 调试】PhotosPickerItem → UIImage → vm.setPreviewBackdrop。
    /// 载完清零 backdropPickerItem，使同一张图被重选也能触发 onChange。载成后自动关设置回取景。
    private func loadBackdropImage(from item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let img = UIImage(data: data) {
                await MainActor.run {
                    vm.setPreviewBackdrop(img)
                    dismiss()   // 关设置，回到取景看效果
                }
            }
        } catch {
            // 静默失败：调试工具，不弹 alert 骚扰。
        }
        await MainActor.run { backdropPickerItem = nil }
    }
}

#Preview {
    SettingsView(vm: CameraViewModel())
        .environmentObject(LocalizationManager())
}
