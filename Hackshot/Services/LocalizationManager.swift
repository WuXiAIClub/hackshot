//
//  LocalizationManager.swift
//  Hackshot
//
//  In-app English ↔ 简体中文 toggle (rewritten from the prior iteration).
//
//  与 55 的差异：
//    - 55 是三态（system / zh / en）。56 PM 决策为**二态**（zh-Hans / en），
//      不提供"跟随系统"。原因：照片教学场景下用户明确希望"我就要看中文/英文"，
//      "跟随系统"会让英语学习者在系统中文环境下看不到英文术语。
//    - AppStorage key 重命名为 `appLanguage`（值域 "zh-Hans" / "en"）。
//    - 不再需要 systemLocale 快照 / refreshSystemLocale —— 用户选择即真相。
//
//  生效路径：
//    - HackshotApp 在根 view 注入 `.environment(\.locale, mgr.locale)`，
//      SwiftUI 整棵树（含 String Catalog 解析、Date/Number formatter）随之切换。
//    - 同时 `.environmentObject(mgr)` 让 SettingsView 能改它。
//    - 注意：iOS Home Screen 的 App 显示名（CFBundleDisplayName）由系统语言决定，
//      InfoPlist.xcstrings 负责双语显示，**不**被应用内开关覆盖（原生行为，符合用户预期）。
//

import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case zhHans = "zh-Hans"
    case en     = "en"

    var id: String { rawValue }

    /// AppStorage / UserDefaults key.
    static let storageKey = "appLanguage"

    /// 显示用 label（SettingsView 用）。注意：故意写 verbatim，不走 String Catalog，
    /// 让"中文"永远显示"中文"、"English"永远显示"English"，不受当前语言影响。
    var displayLabel: String {
        switch self {
        case .zhHans: return "中文"
        case .en:     return "English"
        }
    }
}

@MainActor
final class LocalizationManager: ObservableObject {

    /// 当前选择的语言。变更时同步写 UserDefaults（与 @AppStorage 双向）。
    @Published var current: AppLanguage {
        didSet {
            UserDefaults.standard.set(current.rawValue, forKey: AppLanguage.storageKey)
        }
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: AppLanguage.storageKey)
        // 首次启动无值时，按系统语言推一个合理默认：系统中文 → zh-Hans，否则 en。
        if let raw, let lang = AppLanguage(rawValue: raw) {
            self.current = lang
        } else {
            let sysIsZh = Locale.current.language.languageCode?.identifier == "zh"
            self.current = sysIsZh ? .zhHans : .en
        }
    }

    /// 注入 SwiftUI 环境用的 Locale。
    var locale: Locale {
        Locale(identifier: current.rawValue)
    }

    /// 便利属性：当前是否英文（视图里偶尔直判时用）。
    var isEnglish: Bool { current == .en }
}
