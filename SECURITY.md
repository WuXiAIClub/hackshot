# Security Policy

Thanks for helping keep Hackshot and its users safe.

## Supported versions

Security fixes land on the latest minor release line. Older lines are
not patched.

| Version | Supported |
| ------- | --------- |
| 1.0.x   | ✅        |
| < 1.0   | ❌        |

## Reporting a vulnerability

**Please do not open a public GitHub issue for security problems.**

Use [GitHub Security Advisories](../../security/advisories/new) to
report privately. Include:

- A description of the issue and the impact you observed.
- Steps to reproduce (proof of concept, sample input, screenshots, or
  a short video — whatever helps).
- The app version / build and the iOS version / device model you
  tested on.
- Any suggested mitigation, if you have one.

If you cannot use GitHub Security Advisories for some reason, open a
minimal public issue saying only *"I'd like to report a security
issue privately, please get in touch"* — a maintainer will respond
with an alternative channel. Do **not** include vulnerability details
in the public issue.

## Response targets

We aim for the following turnaround on good-faith reports:

- **Acknowledged:** within **7 calendar days** of receipt.
- **Triage decision** (accepted / not-a-vuln / needs-more-info):
  within **14 calendar days**.
- **Fix for critical issues:** released within **30 calendar days**
  of confirmation, where feasible. Lower-severity fixes may ride
  the next regular release.

If you don't hear back within those windows, please ping the advisory
thread — messages occasionally get lost.

## Disclosure

We follow **coordinated disclosure**. Once a fix is shipped, we will:

1. Publish a GitHub Security Advisory describing the issue and the
   affected versions.
2. Credit the reporter (unless you ask to remain anonymous).
3. Reference the fix commit / release in the changelog.

## Scope

In scope:

- Code in this repository that ships in the Hackshot app.
- Build / release tooling under `ci_scripts/`, `Configs/`, and the
  XcodeGen configuration.

Out of scope:

- Issues in third-party software that Hackshot does not bundle.
- Theoretical issues without a realistic attack scenario on iOS.
- Social-engineering attacks against contributors.

## Safe harbour

We support good-faith security research. If you make a sincere effort
to comply with this policy, we will not pursue or support legal action
against you for accidental, good-faith violations.

Thank you.
