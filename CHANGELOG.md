# Changelog

All notable changes to **Hackshot** (描红相机) are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

🇨🇳 中文版：[CHANGELOG.zh-CN.md](CHANGELOG.zh-CN.md)

## 1.0.0 - 2026-05-28

First public release on the App Store. Build `1059`.
Native Swift / SwiftUI rewrite of the original Flutter app (v5.0+).

### Added

- **77 built-in composition templates** across **12 categories** — classic
  composition, golden ratio, leading lines, geometric frames, spatial
  perspective, pro techniques, leg-lengthening, slimming tricks, street
  candid, seated poses, travel landscape, expression cues.
- **Custom masks** — pick any photo from your library as a semi-transparent
  overlay. Landscape source images are auto-rotated 90° to fit the portrait
  viewfinder.
- **ZoomArc smart dial** — a curved zoom control pinned to the bottom of
  the viewfinder; single-finger drag, no secondary menu.
- **35mm equivalent focal length labels** on the zoom dial, so the numbers
  match what photographers expect rather than raw sensor multipliers.
- **Haptic feedback** on zoom snap points, shutter, focus tap and mode
  switches.
- **Device-orientation-aware UI** — accelerometer-driven text rotation,
  independent of the system rotation lock.
- **Bilingual UI (English / 简体中文)**, including localized composition
  illustrations that swap with the language.
- **Front / rear camera switch** with smooth zoom hand-off.
- **Tap-to-focus** with on-screen focus reticle.
- **Per-template shooting tips** — lighting, pose and framing advice
  rendered directly over the viewfinder.
- **Apple Privacy Manifest** (`PrivacyInfo.xcprivacy`) declaring
  `UserDefaults` (CA92.1) only.

### Changed

- **Bottom bar redesigned** in iOS-native style — five-button layout
  (compositions, custom mask, shutter, flip, settings) replacing the
  legacy stacked controls.
- **Clear-overlay action** moved to a floating affordance so it no longer
  competes with primary controls.
- **Custom mask merged into the Compositions sheet** — a single entry
  point for both built-in templates and user-picked masks.

### Fixed

- Residual large circular PNG mask artifact in the center of the
  viewfinder when switching templates.

### Security / Privacy

- **100% on-device.** No network code on the main path.
- **0 network requests.**
- **0 third-party SDKs** — no analytics, no crash reporting, no ads.
- **0 data collection** — photos live only on your device; written to the
  camera roll only when you tap Save.
- **Apple Privacy Manifest declared**: `PrivacyInfo.xcprivacy` lists
  `UserDefaults` (CA92.1, settings storage) as the sole required-reason
  API.

Release artifacts: GitHub Releases are coming soon. Until a public release page
exists, build from source using the instructions in `README.md`.
