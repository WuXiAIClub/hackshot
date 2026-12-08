# Hackshot

[![Code: PolyForm Noncommercial 1.0.0](https://img.shields.io/badge/Code-PolyForm_Noncommercial_1.0.0-blue.svg)](LICENSE)
[![Assets: CC BY-NC 4.0](https://img.shields.io/badge/Assets-CC_BY--NC_4.0-lightgrey.svg)](LICENSE-ASSETS)
[![Platform](https://img.shields.io/badge/Platform-iOS_18%2B-lightgrey.svg)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange.svg)](https://swift.org)

🌏 **Languages:** English · [简体中文](README.zh-CN.md)

> **Hackshot / 描红相机** is a native iOS camera app for composition tracing:
> overlay a composition guide, pose reference, or your own image on the live
> viewfinder, line up the shot, then take the photo.

Hackshot focuses on one workflow: **trace first, shoot second**. It has no
social feed, no account system, no ads, and no tracking.

Related repositories: **Native iOS mainline** — this repository; **Android
Flutter legacy source release** —
[`WuXiAIClub/hackshot-android-flutter`](https://github.com/WuXiAIClub/hackshot-android-flutter).

Releases: GitHub Releases are coming soon. Until then, build from source with
Xcode.

---

## Source availability and official app policy

Hackshot is a **source-available, non-commercial** source release. It is **not an
OSI-standard open source project**.

The official Hackshot app is committed to being:

- **Free:** no paywall, no "pro" tier, no in-app purchases.
- **Ad-free:** no ad SDKs and no sponsored feed.
- **Tracking-free:** no analytics, no third-party tracking, no account system.
- **Offline-first:** the camera workflow does not require remote services.

The official iOS app is distributed only through the official MiaoShot/Hackshot
Apple Developer account. This repository keeps the source code available for
transparency, learning, auditability, reproducible builds, and personal
non-commercial developer testing.

Allowed under the public non-commercial terms:

- local builds with Xcode;
- installing on your own simulator or personal device for testing;
- learning, study, audit, and issue reproduction;
- private, personal, non-commercial development experiments.

Not allowed without separate written permission from the maintainers:

- public distribution of forks or derivative apps;
- publishing builds to the App Store or any other marketplace;
- paid redistribution, advertising-supported forks, commercial use, or
  commercial derivative products;
- using the Hackshot / MiaoShot names, official bundle identifier, app identity,
  icons, branding, trademarks, or privacy URL in a way that suggests an official
  release or endorsement.

**Commercial use requires separate written permission.** This summary is not
legal advice; consult counsel for commercial licensing questions.

---

## Features

- 📐 **77 built-in composition templates** across 12 categories — classic
  composition, golden ratio, leading lines, geometric framing, spatial
  perspective, professional techniques, leg-lengthening, slimming,
  street-style, seated poses, travel/landscape, and expression cues.
- 🖼️ **Custom overlays** — pick any image from your photo library as a
  translucent template; landscape images auto-rotate to fit portrait framing.
- 🎚️ **ZoomArc** — an arc-shaped zoom slider anchored at the bottom of the
  viewfinder; one-finger drag, no submenus.
- 🔄 **Smooth front/back camera switching** with continuous zoom transitions.
- 👆 **Tap to focus** with on-screen focus-ring feedback.
- 💡 **Per-template shooting tips** — lighting, pose, and composition hints
  surface directly in the UI.
- 🌐 **Bilingual UI (English / Simplified Chinese)** — guide images switch
  with the system language.
- 🧭 **Orientation-aware UI** — accelerometer-driven label rotation,
  independent of the system rotation lock.
- 🔒 **Privacy-first** — zero telemetry, zero third-party SDKs, and zero
  remote runtime dependencies on the main camera path. Photos stay on device.

---

## Getting Started

### Requirements

- macOS with Xcode support
- **Xcode 16+**
- **iOS 18+** deployment target
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- An Apple Developer account and Team ID for signing (the free tier is enough
  to run on a personal device for development)

### Build steps

```bash
# 1. Clone the repository or your fork
#    Public repository: WuXiAIClub/hackshot
#    Replace the URL with your fork if needed.
git clone https://github.com/WuXiAIClub/hackshot.git
cd hackshot

# 2. Set up your signing team
cp Configs/DeveloperTeam.xcconfig.template Configs/DeveloperTeam.xcconfig
$EDITOR Configs/DeveloperTeam.xcconfig
# Fill in your Apple Team ID. See Configs/README.md for details.

# 3. Generate the Xcode project
brew install xcodegen
xcodegen generate

# 4. Open and run
open Hackshot.xcodeproj
```

In Xcode, select your team under **Signing & Capabilities** if prompted, pick a
simulator or connected device, and press ⌘R.

The repository keeps the product bundle identifier and privacy policy URL used
by the official app. Private local builds for non-commercial testing may use the
repository defaults, but any fork or derivative app must use its own signing,
bundle identifier, App Store metadata, privacy policy, branding, and compliance
materials before any distribution.

---

## Architecture

Hackshot is organised as a thin SwiftUI app shell on top of four local Swift
Package Manager modules. **No remote Swift Package dependencies. No CocoaPods.**

- **Catalog** — composition data models and JSON loading.
- **CameraKit** — `AVFoundation` wrapper for capture, zoom, focus, and saving.
- **OverlayKit** — SwiftUI overlay layer for guides, poses, tips, and user
  images.
- **PoseAI** — on-device pose inference scaffold; currently reserved for a
  future opt-in feature.

### Package graph

```text
Hackshot (App)
  ├── Catalog
  ├── CameraKit  → Catalog
  ├── OverlayKit → Catalog
  └── PoseAI     → Catalog
```

---

## Project structure

```text
hackshot/
├── project.yml                  # XcodeGen config → Hackshot.xcodeproj
├── Hackshot/                    # App target (SwiftUI)
│   ├── HackshotApp.swift
│   ├── ContentView.swift
│   ├── Views/                   # CameraView, BottomBar, CompositionPicker, ZoomArc, ...
│   ├── Services/
│   ├── Info.plist
│   ├── PrivacyInfo.xcprivacy
│   └── Resources/
│       ├── Assets.xcassets
│       ├── Localizable.xcstrings
│       └── compositions/        # catalog.json + guide/pose/thumb assets (EN + ZH)
├── Packages/                    # Local Swift Packages — zero remote deps
│   ├── Catalog/
│   ├── CameraKit/
│   ├── OverlayKit/
│   └── PoseAI/
├── HackshotTests/               # XCTest
├── Configs/                     # xcconfig templates (signing, build flags)
└── .github/                     # Issue & PR templates
```

---

## Contributing

Hackshot is currently the official app's source-available release, published for
transparency, learning, auditability, and reproducible builds. It is not
currently run as a community-developed app, and maintainers are **not accepting
collaborative product development** at this stage.

Maintainers are not accepting pull requests that change app behavior or product
code at this stage. For feature ideas or product changes, please open an issue
first.

Security, privacy, licensing, documentation, and reproducible-build issues are
welcome as issues. Maintainers may request a minimal PR after discussion.

If future contributions are accepted into the official app, contributors will be
credited in the app information/about screen and on the official website. Please
read [`CONTRIBUTING.md`](CONTRIBUTING.md) and
[`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) before opening an issue or PR.

For security issues, please follow [`SECURITY.md`](SECURITY.md) instead of
opening a public issue.

---

## License

Hackshot uses separate licenses for code and generated assets:

- **Source code:** PolyForm Noncommercial License 1.0.0 (see
  [`LICENSE`](LICENSE)). Non-commercial local builds, learning, audit, issue
  reproduction, and personal developer testing are allowed. Commercial use,
  public distribution of forks or derivative apps, marketplace publication,
  paid redistribution, and ad-supported forks require separate written
  permission.
- **Assets:** composition templates, images, and accompanying text in
  `Hackshot/Resources/compositions/` are licensed under Creative Commons
  Attribution-NonCommercial 4.0 International (CC BY-NC 4.0; see
  [`LICENSE-ASSETS`](LICENSE-ASSETS)).

The Hackshot / MiaoShot brand, app name, icons, bundle identifier, official app
identity, and trademarks are not granted by these licenses. See
[`NOTICE`](NOTICE) for attribution notes.

---

## Acknowledgments

- Composition template images and text were generated with **GPT-Image-2** and
  are made available under CC BY-NC 4.0 as described above.
- Built on Apple's `AVFoundation` and `SwiftUI` frameworks.
- Thanks to everyone who files useful issues and uses the app in the wild.
