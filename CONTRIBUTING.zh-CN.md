# 为 Hackshot（描红相机）贡献

首先，感谢你愿意花时间参与反馈。Hackshot 希望做一款小而专注、不夹带多余东西的
构图描红相机；任何改进建议和反馈都很珍贵。

本项目代码按 PolyForm Noncommercial License 1.0.0 以 source-available / 源码公开方式
发布，生成资产按 CC BY-NC 4.0 授权。它不是 OSI 标准开源项目。本仓库服务于官方
Hackshot/MiaoShot 产品；维护者会根据产品方向、隐私承诺、UX 质量、许可证兼容性和
维护能力来决定是否接受 Issue 或贡献。

🌏 **语言：** [English](CONTRIBUTING.md) · 简体中文

---

## 行为准则

本项目遵循 [Contributor Covenant 行为准则](CODE_OF_CONDUCT.md)。参与本项目即表示
你同意遵守该准则。发现不可接受行为时，请按该文档列出的渠道报告。

---

## 当前阶段的贡献范围

当前阶段，这个仓库主要是官方 App 的 source-available / 源码公开发布，用于透明、
学习、审计和可复现构建；它目前不是一个集体开发的 App。维护者当前不接受共同贡献
或协作式产品开发（not accepting collaborative product development at this stage）。

维护者暂不接受直接改变实际代码、产品行为或产品方向的 pull request。如果你有功能
想法或产品改动建议，请先开 Issue 讨论范围，再决定是否需要实现。

Bug、安全、隐私、许可证、文档或可复现构建相关问题欢迎先发 Issue。对安全、隐私、
许可证或文档问题，维护者确认后可能邀请提交最小 PR。

如果未来确实有贡献被官方 App 接受，维护者会在 App 信息/About 页面以及官网增加
贡献者名单（contributors will be credited）。

---

## 官方 App 分发

官方 iOS App 仅由维护者控制的 MiaoShot/Hackshot 官方账号（Apple Developer account）分发。

提交贡献并不授予你以下权利：

- 发布或管理官方 App Store App；
- 上传构建、修改签名或控制 App Store 元数据；
- 以官方 Hackshot/MiaoShot 团队身份对外代表项目；
- 获得 App Store 页面署名、发布说明署名、收益分成或任何商业化权利，除非维护者
  另行书面同意。

项目许可证允许本地构建、个人设备安装、学习、审计、问题复现和个人非商业开发者测试。
构建 fork 前，请修改 bundle id、签名配置、显示名称、品牌和隐私链接，使其与官方 App
清楚区分。

未经维护者另行书面许可，本仓库不授权任何人二次分发官方 App、公开分发 fork 或衍生
App、上架 App Store 或其他应用市场、使用官方 bundle id、名称、品牌、图标、商标资产、
收费、加入广告，或创建商业化衍生产品。

Commercial use requires separate written permission. 本文档不是法律意见；商业授权问题
请咨询专业法律顾问。

---

## 报告 bug

提交 bug 前请：

1. 搜索 [已有 issues](../../issues)，避免重复。
2. 尽量在最新 `main` 上复现。
3. 使用 **Bug report** 模板创建 issue。模板会要求设备型号、iOS 版本、构建版本和
   复现步骤，请尽量填写完整。

**安全漏洞** 请不要提交公开 issue，请按 [`SECURITY.md`](SECURITY.md) 处理。

---

## 提出功能建议

请使用 **Feature request** 模板创建 issue。有效的建议通常包括：

- 用户问题，而不只是解决方案；
- 受影响的人群以及问题出现频率；
- 如果已有想法，可以描述大致 UX；
- 为什么它符合项目原则：免费、离线、无账号、无广告、无追踪、隐私优先。

需要联网、遥测、账号、广告或付费层级的提案，官方 App 基本会拒绝。

---

## 提交 pull request

由于 Hackshot 目前不是一个集体开发的 App，且当前不接受协作式产品开发，请不要在未先
讨论的情况下直接提交改变实际代码或产品行为的 pull request。功能想法、产品改动或较大
的实现方案，请先开 Issue 讨论。

文档、错别字、可复现构建、安全/隐私或许可证说明等小范围修正，可以在讨论后考虑；维护者
可能邀请提交最小 PR。

1. **Fork** 仓库，并从 `main` 创建功能分支：
   ```bash
   git checkout -b feat/short-description
   ```
2. **本地构建并运行 App** 后再推送。设置步骤见
   [`README.zh-CN.md`](README.zh-CN.md#开始使用)。
3. **行为变化请添加或更新测试。** 测试位于 `HackshotTests/` 以及各 Package 的
   `Tests/` 目录。
4. **保持改动聚焦。** 一个 PR 只解决一个问题；重构和功能混在一起会很难审阅。
5. **写清楚 PR 描述。** 包括改了什么、为什么改、如何测试、是否有后续事项。
6. **确认你有权贡献这份内容。** 如果包含第三方材料，请在 PR 描述里说明来源和
   许可证。
7. **向 `main` 提交 PR。** PR 模板会引导你完成其余信息。

维护者会尽快审阅。审阅中可能会有来回讨论，这是正常流程；请不要把它理解为针对
个人。即使已经讨论过，如果 PR 不适合官方项目，仍可能被关闭。

---

## 代码风格

- **Swift API Design Guidelines** —— 命名、可选值、访问控制等遵循 Apple 惯例。
- **SwiftLint** —— 配置位于仓库根目录 `.swiftlint.yml`；不要在未讨论的情况下关闭规则。
- **4 个空格、不用 tab**，文件末尾保留换行，使用 LF 行尾。
- **新增第三方依赖前请先讨论。** 零远程 SPM 包是项目特性，不是偶然。
- **相机主链路禁止网络请求。** 永远如此。

---

## Commit message

建议使用简短、祈使句式的提交信息。鼓励但不强制使用 Conventional Commits：

```text
feat(camera): add tap-to-focus indicator
fix(overlay): correct rotation when landscape image picked
docs: clarify XcodeGen step in README
```

首行尽量控制在约 72 字符以内；需要解释背景时再添加正文。

---

## 贡献的许可

本项目当前不要求单独签署 CLA。

向本仓库提交贡献即表示你确认：

1. 你有权贡献这份内容；
2. 你的贡献按项目相同许可证授权：
   - **代码：** PolyForm Noncommercial License 1.0.0；
   - **资产**（图片、构图文案等）：Creative Commons Attribution-NonCommercial
     4.0 International（CC BY-NC 4.0）；
3. 如被接受，贡献可以纳入由 Hackshot/MiaoShot 维护者发布的官方 App 和源码公开版本。

你仍保留自己贡献内容的版权；项目获得的是按上述条款使用该贡献的许可。如果你贡献
的内容并非完全由你拥有（例如复制自其他项目的片段），请在 PR 描述中说明来源和
许可证，以便确认兼容性。

由于公开许可证是非商业许可，且维护者未来可能需要商业授权灵活性，被接受的贡献如需
用于商业授权或商业分发，可能需要额外书面协议。

---

再次感谢，祝玩得开心。
