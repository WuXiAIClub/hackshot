import SwiftUI

@main
struct HackshotApp: App {
    /// In-app language toggle source of truth.
    @StateObject private var locale = LocalizationManager()

    init() {
        // TODO: global styling / orientation lock / status bar configuration

        // Issue #6: 清理已废弃的开关 key（代码中已无消费方）。
        // 上一版装过的用户会留下一个无意义的 UserDefaults 项，这里主动除名。
        UserDefaults.standard.removeObject(forKey: "guideLinesVisible")
        // Issue #7: 同上 —— "拍照后保存到相册" 开关从未被任何拍照路径读取（死开关），
        // 本期连同 UI 一起移除，把旧用户残留的 AppStorage 一并清掉。
        UserDefaults.standard.removeObject(forKey: "saveToLibraryOnCapture")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                // ⚠️ 不要在根 view 加 .ignoresSafeArea()：safe area 会被抹成 0，
                // 导致 TopToolbar 被 status bar / Dynamic Island 吞掉（build 1003 回归）。
                // safe area 由 CameraView 内层局部 ignore（预览铺底）处理，根 view 保持默认。
                .environmentObject(locale)
                // 关键：把 LocalizationManager 选择的 locale 推给 SwiftUI 环境，
                // String Catalog / Text / Formatter 都会自动跟随，实现"不重启切换"。
                .environment(\.locale, locale.locale)
                // 当 locale.current 变化时显式重建 ContentView 一次，
                // 确保所有 @AppStorage 派生 view 都重新评估（防止个别地方缓存旧 locale）。
                .id(locale.current.rawValue)
        }
    }
}
