# Security and Quality

This document describes how Slotnr handles security, how to report a
vulnerability, and the quality practices the project follows.

## Supported Versions

Only the latest release of Slotnr is supported. We encourage all users to keep
Slotnr updated to the latest version.

| Version | Supported |
| --- | --- |
| Latest release | Yes |
| Previous releases | No |

## Reporting a Vulnerability

Please report security vulnerabilities privately through GitHub:

[Report a vulnerability](https://github.com/suriyaprakhash/slotnr/security/advisories/new)

Please include:

- A description of the vulnerability
- Steps to reproduce it
- The expected and actual behavior
- Relevant macOS and Slotnr versions
- Logs, screenshots, or proof-of-concept code, when available

Do not report security vulnerabilities in public GitHub issues.

We will review the report, assess its impact, and work on a fix for the latest
release when appropriate. We will coordinate disclosure and credit with the
reporter when possible.

## Security Practices

- Slotnr uses the macOS Accessibility API only to discover and move application
  windows.
- Downloaded Sparkle updates are verified using EdDSA signatures.
- Analytics collection can be disabled in **Settings → Privacy & Analytics**.
- Signing credentials and the Sparkle private key are not stored in this
  repository.
- Release builds use a Developer ID signature and are notarized.

## Quality Practices

Slotnr is built and verified with the standard Xcode toolchain. The following
commands are the source of truth for building and testing the app:

| Command | Purpose |
| --- | --- |
| `make build` | Build `build/Slotnr.app` (ad-hoc signed) |
| `make run` | Build and launch the app |
| `make reg-test` | Run the test suite (`swift test -j 1`) |
| `make dmg` | Build the app and create an ad-hoc-signed DMG |
| `make clean` | Remove build output |

- **Tests are serial.** The suite runs with `swift test -j 1` because parallel
  Swift builds race in the TestingMacros plugin. Keep it that way.
- **Tests live in `Tests/SlotnrTests/`** and cover settings, saved layout,
  screen orientation, slot persistence, snap zone geometry, and window history.
- New logic should ship with tests in the same change.
- A change is not considered done until `make build` and `make reg-test` pass.
- There is no CI gate on pull requests at present, so authors are responsible
  for running the build and tests locally before opening a PR.
