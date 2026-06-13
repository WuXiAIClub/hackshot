# Contributing to Hackshot

First — thanks for taking the time to share feedback. Hackshot exists because
people care enough to make a small, focused, no-BS camera app better.

This project is source-available under PolyForm Noncommercial License 1.0.0 for
code and CC BY-NC 4.0 for generated assets. It is not an OSI-standard open
source project. This repository is maintained for the official Hackshot/MiaoShot
product, so issue and contribution review is guided by product direction,
privacy, UX quality, licensing, and maintenance capacity.

🌏 **Languages:** English · [简体中文](CONTRIBUTING.zh-CN.md)

---

## Code of Conduct

This project follows the [Contributor Covenant Code of Conduct](CODE_OF_CONDUCT.md).
By participating, you agree to uphold it. Please report unacceptable behaviour
through the channel listed in that document.

---

## Contribution scope at this stage

Hackshot is currently the official app's source-available release, published for
transparency, learning, auditability, and reproducible builds. It is not
currently run as a community-developed app, and maintainers are **not accepting
collaborative product development at this stage**.

At this stage, maintainers are not accepting pull requests that change app
behavior, product code, or product direction. For feature ideas or product
changes, please open an issue first so the scope can be discussed before anyone
spends time on implementation.

Issues about bugs, security, privacy, licensing, documentation, or reproducible
build problems are welcome. For security, privacy, license, or documentation
issues, maintainers may request a minimal pull request after discussion.

If future contributions are accepted into the official app, contributors will be
credited in the app information/about screen and on the official website.

---

## Official app distribution

The official iOS app is distributed only by the official MiaoShot/Hackshot Apple
Developer account controlled by the maintainers.

Submitting a contribution does **not** grant any right to:

- publish or manage the official App Store app;
- upload builds, change signing, or control App Store metadata;
- represent yourself as the official Hackshot/MiaoShot team;
- receive App Store listing credit, release-note credit, revenue share, or any
  monetization right unless the maintainers separately agree in writing.

Local builds, personal device installs, learning, audit, issue reproduction, and
personal non-commercial developer testing are allowed under the project licenses.
Before building a fork, change your bundle identifier, signing configuration,
display name, branding, and privacy policy URL so it is clearly separate from
the official app.

This repository does not grant permission to redistribute the official app,
publicly distribute forks or derivative apps, publish builds to the App Store or
any other marketplace, use the official bundle identifier, names, branding,
icons, or trademarked assets, charge money, include ads, or create commercial
derivatives without separate written permission from the maintainers.

Commercial use requires separate written permission. This document is not legal
advice; consult counsel for commercial licensing questions.

---

## Reporting bugs

Before filing a bug, please:

1. Search [existing issues](../../issues) to avoid duplicates.
2. Reproduce on the latest `main` if possible.
3. Open a new issue using the **Bug report** template. The template will ask for
   device model, iOS version, build, and reproduction steps — please fill it all
   in.

For **security vulnerabilities**, do **not** open a public issue. Follow
[`SECURITY.md`](SECURITY.md) instead.

---

## Suggesting features

Open an issue with the **Feature request** template. Useful proposals include:

- The user problem, not just the solution.
- Who it helps and how often it matters.
- A rough idea of the UX, if you have one.
- Why it fits the project's principles: free, offline, no account, no ads, no
  tracking, privacy first.

Proposals that require networking, telemetry, accounts, advertising, or paid
tiers will almost certainly be declined for the official app.

---

## Submitting a pull request

Because Hackshot is not currently run as a community-developed app and is not
accepting collaborative product development at this stage, please do not open
pull requests that change app behavior or product code without prior maintainer
discussion. Open an issue first for feature ideas, product changes, or larger
implementation proposals.

Small documentation, typo, build-reproducibility, security/privacy, or license
clarification fixes may be considered after discussion, and maintainers may
invite a minimal PR.

1. **Fork** the repository and create a feature branch from `main`:
   ```bash
   git checkout -b feat/short-description
   ```
2. **Build and run the app locally** before pushing. See
   [`README.md`](README.md#getting-started) for setup.
3. **Add or update tests** when you change behaviour. Tests live in
   `HackshotTests/` and the per-package `Tests/` folders.
4. **Keep the change focused.** One concern per PR. Refactors and feature work
   in the same PR are hard to review.
5. **Write a clear PR description.** What changed, why, how you tested it, and
   any follow-ups.
6. **Confirm you have the right to contribute the work.** If your change includes
   third-party material, disclose its source and license in the PR description.
7. **Open the PR** against `main`. The PR template will walk you through the
   rest.

A maintainer will review as soon as we can. Expect back-and-forth — that's how
reviews work; please don't take it personally. Some PRs may still be closed even
after discussion if they do not fit the official project.

---

## Coding style

- **Swift API Design Guidelines** — follow Apple's conventions for naming,
  optionals, and access control.
- **SwiftLint** — configuration lives at `.swiftlint.yml` in the repo root;
  please don't disable rules without discussion.
- **4 spaces, no tabs**, trailing newline, LF line endings.
- **No new third-party dependencies** without discussing first. Zero remote SPM
  packages is a feature, not an accident.
- **No network calls on the camera path.** Ever.

---

## Commit messages

Short, imperative, lowercase first letter after the type. Conventional Commits
is encouraged but not required:

```text
feat(camera): add tap-to-focus indicator
fix(overlay): correct rotation when landscape image picked
docs: clarify XcodeGen step in README
```

Keep the first line under ~72 characters; add a body if the change needs
explanation.

---

## Licensing of contributions

There is no separate CLA to sign at this stage.

By submitting a contribution to this repository, you confirm that:

1. you have the right to contribute the work;
2. your contribution is licensed under the same terms as the project:
   - **Code:** PolyForm Noncommercial License 1.0.0;
   - **Assets** (images, composition text, etc.): Creative Commons
     Attribution-NonCommercial 4.0 International (CC BY-NC 4.0); and
3. if accepted, your contribution may be included in official app releases and
   source-available releases maintained by the Hackshot/MiaoShot maintainers.

You retain copyright on your contribution; the project receives the license to
use it under those terms. If you're contributing something you don't fully own
(for example, a snippet copied from another project), disclose its origin and
license in the PR description so we can confirm compatibility.

Because the public license is non-commercial and the maintainers may need
commercial licensing flexibility in the future, an accepted contribution may
require an additional written agreement before it can be used in a commercial
license or commercial distribution.

---

Thanks again. Have fun.
