# Build 号管理（防漂移）

## Build 号在哪两处

| 位置 | 角色 | 谁写 |
|---|---|---|
| `project.yml` → `CURRENT_PROJECT_VERSION` | **权威源**（XcodeGen 模板） | 人手改 |
| `Hackshot.xcodeproj/project.pbxproj` → `CURRENT_PROJECT_VERSION = NNNN;`（多处） | XcodeGen 生成出来、实际编译用的值 | `xcodegen generate` 写 |

`MARKETING_VERSION`（面向用户的 1.x.x）同理，也在这两处。

## 为什么会漂移

- 在 Xcode 里手动改了 build 号 → 只动了 `.pbxproj`，没回写 `project.yml`
- 改了 `project.yml` 但忘记 `xcodegen generate` → `.pbxproj` 还是旧值
- 本地 build 用 `.pbxproj` 的值；**Xcode Cloud 会跑 `ci_scripts/ci_post_clone.sh` → `xcodegen generate`，强制按 `project.yml` 覆盖 `.pbxproj`**
  → 所以漂移在 Xcode Cloud 上等于「pbxproj 值被无视，project.yml 才算数」，开发者本地看到的版本号会和云端打的包不一致

## Bump 流程（每次发版）

1. 改 `project.yml` 里 `CURRENT_PROJECT_VERSION`（+1）
2. `xcodegen generate`（同步到 `.pbxproj`）
3. `git diff` 确认两个文件都改了
4. commit + push

## Pre-commit hook（防漂移）

仓库自带 `.githooks/pre-commit`，会在每次 commit 前对比两处的 build 号，不一致就阻止 commit。

**启用（每个 clone 都要做一次）：**

```bash
git config core.hooksPath .githooks
```

启用后任何不一致都会被拦下，提示先跑 `xcodegen generate`。

## Xcode Cloud 行为确认

`ci_scripts/ci_post_clone.sh`：

```sh
brew install xcodegen
xcodegen generate
```

→ **会**覆盖 `.pbxproj`。因此 Xcode Cloud 打的包 build 号 = `project.yml` 的值，与 pbxproj 当前值无关。本地构建（直接 `xcodebuild` / Xcode GUI 不跑 xcodegen）则用 pbxproj 的值。两边一致才能保证版本号不串。
