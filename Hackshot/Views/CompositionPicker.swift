import SwiftUI
import Catalog
import OverlayKit

/// 底部弹出的构图选择器（45% 屏高）。
///
/// Composition picker (refs #2) — mirrors the layout of the earlier iteration's `CompositionPickerView`.
/// (commit ae803828 / e206ddc7) 重写：
///   - 顶部 12 个 category tab（水平横滚 capsule）
///   - 默认选第一个 tab
///   - 切 tab 时 grid 重新筛选 + scroll-to-top（55 行为：grid 内容换了，自然回到顶部）
///   - tab 选中态 scroll-to-center（与 55 一致）
///   - grid 视觉保持 56 既有风格（adaptive minimum: 90、gold 选中边框、warmWhite 标题）
///
/// 12 个 category 名单 = catalog.json 实际数据（zh-Hans label），见 `Self.allCategories`。
/// 显示名走 String Catalog 的 `category.<key>` 键，缺失时回退 raw zh label（55 等价行为）。
struct CompositionPicker: View {
    let compositions: [Composition]
    let selected: Composition?
    let onSelect: (Composition) -> Void
    let onClose: () -> Void
    /// 是否已有自定义蒙版（用于卡片右上角"已设置"角标 + gold 边框）。
    /// 由 CameraView 注入 `vm.userImage != nil` 当前值，picker 内只读。
    var hasCustomMask: Bool = false
    /// 用户点击自定义蒙版大卡时回调（CameraView 在此打开系统 PhotosPicker）。
    var onSelectCustomMask: () -> Void = {}

    /// SwiftUI 环境 locale（LocalizationManager 注入）——
    /// Reads the SwiftUI environment locale instead of `Locale.current`, so in-app language switching
    /// category tab / thumbnail 名能立即跟随。
    @Environment(\.locale) private var envLocale
    private var isEnglishLocale: Bool {
        envLocale.language.languageCode?.identifier == "en"
    }

    /// 上次选中的 category（跨 picker 打开记忆，与 55 `lastSelectedCategory` 等价）。
    @AppStorage("lastSelectedCategory") private var lastCategory: String = ""

    /// 当前选中的 category（zh-Hans 原始 label 作为 key）。
    @State private var selectedCategory: String = ""

    private let columns = [
        GridItem(.adaptive(minimum: 90), spacing: 12)
    ]

    /// 12 个 category 的 canonical 顺序（与 55 `categoryLabel` switch 完全一致）。
    /// 注意：这是 SDD §C.8 规定的展示顺序，**不要**改成 catalog 出现顺序——
    /// 55 是用 `CatalogService.categories()` 返回固定 12 项数组，顺序也是这个。
    /// 自定义 tab 的 sentinel value。**不在 catalog 内**，专用来标记
    /// CompositionPicker 顶部第 1 位的"自定义蒙版"虚拟分类。
    /// 选中它时 grid 不走 thumbnail 网格，而是渲染单张 customMaskCard。
    private static let customCategory: String = "自定义"

    private static let allCategories: [String] = [
        "经典构图",
        "黄金比例",
        "线条引导",
        "几何框架",
        "空间透视",
        "专业技法",
        "腿长显高",
        "显瘦技巧",
        "街拍随性",
        "坐姿系列",
        "旅拍风景",
        "表情引导",
    ]

    /// 实际出现在 catalog 中的 category（按 canonical 顺序过滤）。
    /// catalog 缺某个 category 时（理论不会）自动隐藏对应 tab。
    ///
    /// **build 1052 / feat/mask-into-composition-picker** —— 在结果最前插入
    /// `customCategory` 这一虚拟 tab（不依赖 catalog 内容是否包含它）。
    /// 真实 category 顺序与 canonical 一致；"自定义"始终是第 1 位。
    private var availableCategories: [String] {
        let present = Set(compositions.compactMap { $0.category })
        let real = Self.allCategories.filter { present.contains($0) }
        return [Self.customCategory] + real
    }

    /// 真实 category 列表（不含 `customCategory`）。
    /// 用于决定默认选中——默认仍选第一个**真实** category（"经典构图"），
    /// 不会落到"自定义"上。
    private var realCategories: [String] {
        let present = Set(compositions.compactMap { $0.category })
        return Self.allCategories.filter { present.contains($0) }
    }

    private var filteredItems: [Composition] {
        // 自定义 tab 不走 grid，返回空——`grid` body 会渲染 customMaskCard 替代。
        if selectedCategory == Self.customCategory { return [] }
        guard !selectedCategory.isEmpty else { return compositions }
        return compositions.filter { ($0.category ?? "") == selectedCategory }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            categoryTabs
            grid
        }
        .frame(maxWidth: .infinity)
        .frame(height: UIScreen.main.bounds.height * 0.45)
        .background(OverlayTokens.bg.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(alignment: .top) {
            Capsule().fill(OverlayTokens.warmWhite.opacity(0.3))
                .frame(width: 36, height: 4).padding(.top, 6)
        }
        .ignoresSafeArea(edges: .bottom)
        .onAppear {
            // 默认选第一个**真实** tab（"经典构图"），**不**默认落在"自定义"上（spec §2.8）。
            // 如果之前选过的 category（含"自定义"）仍在 available 列表里则恢复 —— 用户主动
            // 选过"自定义"的话下次打开 picker 自然回到那里，是符合直觉的；只是初始默认不去。
            let cats = availableCategories
            let real = realCategories
            if !lastCategory.isEmpty, cats.contains(lastCategory) {
                selectedCategory = lastCategory
            } else if let firstReal = real.first {
                selectedCategory = firstReal
            } else if let first = cats.first {
                // 兜底：catalog 完全空时也至少能落到"自定义"。
                selectedCategory = first
            }
        }
    }

    // MARK: - Header
    private var header: some View {
        HStack {
            Text("picker.title")
                .font(.headline)
                .foregroundStyle(OverlayTokens.warmWhite)
            Spacer()
            Button { onClose() } label: {
                Image(systemName: "chevron.down")
                    .foregroundStyle(OverlayTokens.warmWhite.opacity(0.7))
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    // MARK: - Category tabs (水平横滚 capsule)
    private var categoryTabs: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(availableCategories, id: \.self) { cat in
                        Button {
                            selectedCategory = cat
                            lastCategory = cat
                        } label: {
                            Text(Self.categoryLabel(cat))
                                .font(.system(size: 13, weight: .regular))
                                .foregroundStyle(cat == selectedCategory
                                                 ? Color.black
                                                 : OverlayTokens.warmWhite.opacity(0.6))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule().fill(
                                        cat == selectedCategory
                                        ? OverlayTokens.gold
                                        : OverlayTokens.warmWhite.opacity(0.1)
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                        .id(cat)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            // iOS 16 兼容写法（单参数闭包）。`onChange(of:initial:_:)` 双参数版本要求 iOS 17。
            .onChange(of: selectedCategory) { newValue in
                guard !newValue.isEmpty else { return }
                withAnimation { proxy.scrollTo(newValue, anchor: .center) }
            }
        }
    }

    // MARK: - Grid
    /// ScrollViewReader 包一层，切 tab 时把 grid 滚回顶部（55 行为：换 category 内容就回到顶）。
    ///
    /// **build 1052** —— 选中"自定义" tab 时改渲染单张大卡 `customMaskCard`，
    /// 不走 LazyVGrid（spec §2.4）。
    private var grid: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // 顶部锚点
                Color.clear.frame(height: 0).id("grid.top")

                if selectedCategory == Self.customCategory {
                    customMaskCard
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 24)
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredItems) { item in
                            thumbnail(item: item, selected: selected?.id == item.id)
                                .onTapGesture { onSelect(item) }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .onChange(of: selectedCategory) { _ in
                proxy.scrollTo("grid.top", anchor: .top)
            }
        }
    }

    // MARK: - Custom mask card (build 1052)

    /// 自定义蒙版大卡。占满 grid 横向 padding，1 张大卡。
    /// tap 整张卡 → `onSelectCustomMask()` → CameraView 弹系统 PhotosPicker。
    /// 已设置蒙版时（`hasCustomMask == true`）右上角显示"已设置"角标 + gold 边框。
    private var customMaskCard: some View {
        Button(action: onSelectCustomMask) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 28, weight: .regular))
                    .foregroundStyle(hasCustomMask ? OverlayTokens.gold : OverlayTokens.warmWhite)
                    .frame(width: 48, height: 48)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    Text("custom_mask.title")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(OverlayTokens.warmWhite)
                    Text("custom_mask.desc")
                        .font(.system(size: 12))
                        .foregroundStyle(OverlayTokens.warmWhite.opacity(0.7))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 4) {
                        Text("custom_mask.cta")
                            .font(.system(size: 12, weight: .medium))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(OverlayTokens.gold)
                    .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(OverlayTokens.warmWhite.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(hasCustomMask ? OverlayTokens.gold : Color.clear, lineWidth: 1.5)
            )
            .overlay(alignment: .topTrailing) {
                if hasCustomMask {
                    Text("custom_mask.badge_on")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(OverlayTokens.gold, in: Capsule())
                        .padding(8)
                }
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func thumbnail(item: Composition, selected: Bool) -> some View {
        VStack(spacing: 4) {
            ZStack {
                if let img = CompositionResourceLoader.thumbImage(
                    for: item,
                    english: isEnglishLocale
                ) {
                    Image(uiImage: img)
                        .resizable().scaledToFill()
                } else {
                    Color.white.opacity(0.06)
                }
            }
            .frame(width: 84, height: 84)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(selected ? OverlayTokens.gold : Color.clear, lineWidth: 2)
            )

            Text(item.displayName(english: isEnglishLocale))
                .font(.caption2)
                .lineLimit(1)
                .foregroundStyle(selected
                                  ? OverlayTokens.gold
                                  : OverlayTokens.warmWhite.opacity(0.8))
        }
    }

    // MARK: - Category label (i18n)
    /// 把 catalog 里的 zh-Hans category label 映射到 String Catalog key。
    /// 未知 category 回退到原始字符串（与 55 `categoryLabel` 等价兜底）。
    static func categoryLabel(_ category: String) -> LocalizedStringKey {
        switch category {
        case "自定义":     return "category.custom"
        case "经典构图":   return "category.classic"
        case "黄金比例":   return "category.golden_ratio"
        case "线条引导":   return "category.leading_lines"
        case "几何框架":   return "category.frame"
        case "空间透视":   return "category.perspective"
        case "专业技法":   return "category.pro_techniques"
        case "腿长显高":   return "category.long_legs"
        case "显瘦技巧":   return "category.slimming"
        case "街拍随性":   return "category.street"
        case "坐姿系列":   return "category.sitting"
        case "旅拍风景":   return "category.travel_scenery"
        case "表情引导":   return "category.expression"
        default:           return LocalizedStringKey(category)
        }
    }
}
