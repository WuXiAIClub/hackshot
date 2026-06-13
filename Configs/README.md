# Configs/

Per-developer build configuration. This directory contains an `.xcconfig`
template that holds your **Apple Developer Team ID** outside of the tracked
project files, so the repo stays free of personal identifiers.

## One-time setup

```sh
cp Configs/DeveloperTeam.xcconfig.template Configs/DeveloperTeam.xcconfig
# open Configs/DeveloperTeam.xcconfig and set DEVELOPMENT_TEAM = <your team id>
```

`Configs/DeveloperTeam.xcconfig` is listed in `.gitignore` and will not be
committed. The template file (`*.template`) is tracked, so other
contributors know how to bootstrap.

## How it gets picked up

`project.yml` references this xcconfig via XcodeGen's `configFiles`. When
you (or Xcode Cloud's `ci_post_clone.sh`) run `xcodegen generate`, the
generated `.xcodeproj` will use `$(DEVELOPMENT_TEAM)` from
`Configs/DeveloperTeam.xcconfig` for both Debug and Release.

If you don't need code signing (e.g. you only build the SPM packages /
unit tests on a sim), an empty `DEVELOPMENT_TEAM =` value is fine —
Xcode will simply skip team-based signing.

## Finding your Team ID

- Apple Developer Portal → Membership → "Team ID"
- or: Xcode → Settings → Accounts → select your Apple ID → look at the
  team list (the 10-character identifier next to each team)

A free / personal Apple ID also has a Team ID and works for local
on-device testing — no paid Apple Developer Program membership required.
