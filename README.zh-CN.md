# Hackshot（描红相机）

[![代码：PolyForm Noncommercial 1.0.0](https://img.shields.io/badge/Code-PolyForm_Noncommercial_1.0.0-blue.svg)](LICENSE)
[![资产：CC BY-NC 4.0](https://img.shields.io/badge/Assets-CC_BY--NC_4.0-lightgrey.svg)](LICENSE-ASSETS)
[![平台](https://img.shields.io/badge/Platform-iOS_18%2B-lightgrey.svg)](#前置依赖)
[![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange.svg)](https://swift.org)

🌏 **语言：** [English](README.md) · 简体中文

> **Hackshot / 描红相机** 是一款原生 iOS 构图描红相机：把构图模板、姿势参考
> 或你自己的图片叠加在实时取景画面上，对齐画面后再拍照。

Hackshot 专注一个流程：**先描红、再拍照**。它没有信息流、没有账号、没有广告，
也没有追踪。

相关仓库：**原生 iOS 主线** —— 本仓库；**Android Flutter 旧版源码发布** ——
[`WuXiAIClub/hackshot-android-flutter`](https://github.com/WuXiAIClub/hackshot-android-flutter)。

Releases：GitHub Releases 即将提供。在此之前，请按下方步骤用 Xcode 从源码构建。

---

## 源码公开与官方 App 政策

Hackshot 是一个 **source-available / 源码公开、非商业** 的源码发布项目。它**不是
OSI 标准开源项目**。

官方 Hackshot App 承诺：

- **免费：** 没有付费墙、没有“专业版”、没有内购。
- **无广告：** 没有广告 SDK，也没有赞助信息流。
- **无追踪：** 没有分析埋点、没有第三方追踪、没有账号系统。
- **离线优先：** 相机拍摄流程不依赖远程服务。

官方 iOS App 仅通过 MiaoShot/Hackshot 官方账号（Apple Developer account）分发。
本仓库公开源码，是为了透明、学习、审计、可复现构建，以及个人开发者非商业测试。

公开的非商业条款允许：

- 用 Xcode 本地构建；
- 安装到自己的模拟器或个人设备进行测试；
- 学习、研究、审计和复现问题；
- 私人的、个人的、非商业开发实验。

未经维护者另行书面许可，不允许：

- 公开分发 fork 或衍生 App；
- 上架 App Store 或其他应用市场；
- 收费分发、带广告的 fork、商业使用或商业化衍生产品；
- 使用 Hackshot / MiaoShot 名称、官方 bundle id、App 身份、图标、品牌、商标或
  隐私链接，让用户误以为是官方发布或官方背书。

**Commercial use requires separate written permission.** 本摘要不是法律意见；商业授权
问题请咨询专业法律顾问。

---

## 功能

- 📐 **77 个内置构图模板**，分 12 类 —— 经典构图、黄金比例、线条引导、
  几何框架、空间透视、专业技法、腿长显高、显瘦技巧、街拍随性、坐姿系列、
  旅拍风景、表情引导。
- 🖼️ **自定义蒙版** —— 从相册选择任意图片作为半透明模板；横向图会自动旋转
  以适配竖屏取景。
- 🎚️ **ZoomArc 弧形变焦** —— 弧形变焦控件固定在取景框底部，单指拖动即可，
  不用进入二级菜单。
- 🔄 **前后摄平滑切换**，支持连续变焦过渡。
- 👆 **点按对焦**，带屏幕对焦圈反馈。
- 💡 **每个模板配拍摄建议** —— 用光、姿势、构图要点直接显示在界面上。
- 🌐 **中英双语界面**，构图说明图随系统语言切换。
- 🧭 **方向感知 UI** —— 加速计驱动文字旋转，不依赖系统旋转锁。
- 🔒 **隐私优先** —— 主相机链路零埋点、零第三方 SDK、零远程运行时依赖。
  照片留在本机。

---

## 开始使用

### 前置依赖

- 支持 Xcode 的 macOS
- **Xcode 16+**
- **iOS 18+** 部署目标
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- 一个 Apple 开发者账号和 Team ID（免费账号即可在个人设备上开发运行）

### 构建步骤

```bash
# 1. Clone 仓库或你的 fork
#    公开仓库：WuXiAIClub/hackshot
#    如果使用 fork，请替换成你自己的 URL。
git clone https://github.com/WuXiAIClub/hackshot.git
cd hackshot

# 2. 配置签名 Team
cp Configs/DeveloperTeam.xcconfig.template Configs/DeveloperTeam.xcconfig
$EDITOR Configs/DeveloperTeam.xcconfig
# 填入你自己的 Apple Team ID。详见 Configs/README.md。

# 3. 生成 Xcode 项目
brew install xcodegen
xcodegen generate

# 4. 打开并运行
open Hackshot.xcodeproj
```

在 Xcode 里如有提示，在 **Signing & Capabilities** 里选择你的 Team，挑一个模拟器
或连接的设备，按 ⌘R 即可。

仓库会保留官方 App 使用的 product bundle identifier 和隐私政策 URL。非商业测试的
私有本地构建可以使用仓库默认值；任何 fork 或衍生 App 在分发前都必须使用自己的签名、
bundle id、App Store 元数据、隐私政策、品牌和合规材料。

---

## 架构

Hackshot 是一个轻量 SwiftUI App 外壳，下面是 4 个本地 Swift Package。
**零远程 Swift Package 依赖，零 CocoaPods。**

- **Catalog** —— 构图数据模型与 JSON 加载。
- **CameraKit** —— `AVFoundation` 封装（采集、变焦、对焦、存图）。
- **OverlayKit** —— SwiftUI 叠加层（guide / pose / tips / 用户图片）。
- **PoseAI** —— 端侧姿势推理脚手架；目前保留给未来可选功能。

### 包依赖图

```text
Hackshot (App)
  ├── Catalog
  ├── CameraKit  → Catalog
  ├── OverlayKit → Catalog
  └── PoseAI     → Catalog
```

---

## 项目结构

```text
hackshot/
├── project.yml                  # XcodeGen 配置 → Hackshot.xcodeproj
├── Hackshot/                    # App target（SwiftUI）
│   ├── HackshotApp.swift
│   ├── ContentView.swift
│   ├── Views/                   # CameraView / BottomBar / CompositionPicker / ZoomArc ...
│   ├── Services/
│   ├── Info.plist
│   ├── PrivacyInfo.xcprivacy
│   └── Resources/
│       ├── Assets.xcassets
│       ├── Localizable.xcstrings
│       └── compositions/        # catalog.json + guide/pose/thumb 资源（中英双份）
├── Packages/                    # 本地 Swift Package —— 零远程依赖
│   ├── Catalog/
│   ├── CameraKit/
│   ├── OverlayKit/
│   └── PoseAI/
├── HackshotTests/               # XCTest
├── Configs/                     # xcconfig 模板（签名、构建参数）
└── .github/                     # Issue & PR 模板
```

---

## 贡献

当前阶段，这个仓库主要是官方 App 的 source-available / 源码公开发布，用于透明、
学习、审计和可复现构建；它目前不是一个集体开发的 App。维护者当前不接受共同贡献
或协作式产品开发（not accepting collaborative product development）。

维护者暂不接受直接改变实际代码或产品行为的 PR；功能想法或产品改动请先开 Issue 讨论。

安全、隐私、许可证、文档和可复现构建相关问题欢迎先发 Issue；维护者确认后可能邀请
提交最小 PR。

如果未来确实有贡献被官方 App 接受，维护者会在 App 信息/About 页面以及官网增加
贡献者名单（contributors will be credited）。提 issue 或 PR 前请先阅读
[`CONTRIBUTING.zh-CN.md`](CONTRIBUTING.zh-CN.md)（英文：[`CONTRIBUTING.md`](CONTRIBUTING.md)）
和 [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md)。

安全问题请按 [`SECURITY.md`](SECURITY.md) 处理，不要开公开 issue。

---

## 许可

Hackshot 对代码和生成资产使用不同许可证：

- **源代码：** PolyForm Noncommercial License 1.0.0（见 [`LICENSE`](LICENSE)）。允许
  非商业本地构建、学习、审计、问题复现和个人开发者测试。商业使用、公开分发 fork
  或衍生 App、应用市场上架、收费分发、广告 fork 需要另行书面许可。
- **资产：** `Hackshot/Resources/compositions/` 下的构图模板、图片和相关文案采用
  Creative Commons Attribution-NonCommercial 4.0 International（CC BY-NC 4.0）授权
  （见 [`LICENSE-ASSETS`](LICENSE-ASSETS)）。

Hackshot / MiaoShot 的品牌、App 名称、图标、bundle id、官方 App 身份和商标不随上述
许可证授权。署名说明见 [`NOTICE`](NOTICE)。

---

## 致谢

- 构图模板的图与文案由 **GPT-Image-2** 生成，并按上文说明以 CC BY-NC 4.0 对外授权。
- 基于 Apple `AVFoundation` 与 `SwiftUI`。
- 感谢每一个认真反馈 issue、把这个 App 真的用起来的人。
