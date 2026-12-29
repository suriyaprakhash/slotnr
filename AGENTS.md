# AGENTS.md — Slotnr

Guidance for AI coding agents (Copilot, Claude Code, and similar) working in this repository.
Read this file fully before making changes, and ask the maintainer rather than guessing when a
decision would change the product, the release flow, or the public surface of the app.

## What this project is

Slotnr is an open source (GPLv3) native macOS app that snaps windows into layout zones and saves
up to 25 desktop layouts that can be recalled later. Built with Swift 5.9, SwiftUI, AppKit, and the
macOS Accessibility APIs. Requires macOS 13 or later. Solo maintainer: Suriya Prakhash.

## Repository map

- `Sources/Slotnr/Managers/` — `AccessibilityManager` (permissions), `DesktopManager`
  (display/Spaces discovery), `WindowManager` (window positioning and snapping), `SlotManager`
  (save/recall layouts), `HotkeyManager` (global shortcuts).
- `Sources/Slotnr/Models/` — `SnapZone`, `SavedLayout`, `WindowHistory`, `AppSettings`.
- `Sources/Slotnr/UI/` — `MainDashboardView`, `MenuBarView`, `HUDOverlay`, snap controls,
  `DesignComponents` (shared UI primitives).
- `Sources/Slotnr/AppDelegate.swift`, `main.swift` — app lifecycle.
- `Tests/SlotnrTests/` — unit tests (settings, saved layout, screen orientation, slot
  persistence, snap zone geometry, window history).
- `Resources/` — `Info.plist` (a template, stamped at build time), `App.entitlements`,
  `AppIcon.icns`, DMG installation note.
- `Scripts/` — `config.sh` (single source of truth for app-specific values), build/package/
  notarize/publish scripts, and the local Sparkle public key file.
- `Makefile` — targets that source `Scripts/config.sh`.
- `web/` — the static website, deployed to `gh-pages` by GitHub Actions.
- `PRODUCT.md` / `DESIGN.md` — Impeccable product and design context. They are loaded
  automatically from the repository root by the Impeccable tooling — do not move them.

## Commands

| Command | Purpose |
| --- | --- |
| `make build` | Build `build/Slotnr.app` (ad-hoc signed) |
| `make run` | Build and launch the app |
| `make reg-test` | Run the tests: `swift test -j 1` |
| `make dmg` | Build the app and create an ad-hoc-signed DMG |
| `make icons` | Regenerate the app icons |
| `make clean` | Remove build output |

- **Tests must stay serial** (`-j 1`): parallel Swift builds race in the TestingMacros plugin.
- The test suite (swift-testing) needs the full Xcode toolchain. If `xcode-select -p` points at
  `CommandLineTools`, `make reg-test` fails with `plugin for module 'TestingMacros' not found` —
  fix it with `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`, or run once with
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer make reg-test`.
- `make notarize` and `make release` need Apple notary credentials, a Developer ID certificate,
  and the Sparkle private key, and they publish to GitHub Releases. **Never run them unless the
  user explicitly asked to make a release.**
- Treat `make build` and `make reg-test` as passing before considering any change done.

## Architecture rules (do not drift)

- `Scripts/config.sh` is the single source of truth for app name, version, bundle ID, signing
  identity, and notary team ID. Never hardcode these values in Swift code, other scripts, or the
  Makefile — read them from `config.sh` / the environment the way the existing scripts do.
- `config.sh` is meant to be *sourced*, not executed.
- `Resources/Info.plist` is a template; the build scripts stamp values into it.
- Layouts persist to UserDefaults **and** `~/Library/Application Support/Slotnr/slots.json`.
  Keep the two in sync if you touch persistence.
- Layering: window/display/permission logic belongs in `Managers/`, plain data in `Models/`,
  views in `UI/`. Don't reach into AppKit window manipulation from UI views.
- There is no swiftlint or swiftformat configuration. Match the surrounding code's style.
- Sparkle is the only third-party dependency. Don't add new dependencies without calling it out
  in the PR.

## Localization rules

The app is localized in 14 languages. Every change that adds or edits user-visible text must be
localized in the same change, without being asked.

- "User-visible" covers views, menus, window titles, tooltips, accessibility labels, toasts,
  alerts, and display labels computed in `Models/` or `Managers/`.
- Use `LocalizationManager.shared.localizedString("area.name", default: "English text")`.
  Reuse an existing key when the English text and meaning match.
- Add the key to **all** `Resources/*.lproj/Localizable.strings` files, translated, with matching
  placeholders. `default:` must equal the English value.
- Arguments are converted to strings, so use `%@` (or `%1$@`, `%2$@`), never `%d`.
- Views must observe `LocalizationManager.shared` so they update on language change. AppKit menus
  and window titles must be refreshed in `AppDelegate.refreshLocalizedInterface()`.
- Don't translate the brand name, language names in the picker, keyboard symbols, or persisted
  values and `rawValue`s. Localize those only where they are displayed.
- When removing text, remove its key from every table. When changing the English wording, update
  the translations too.
- `make reg-test` checks key and placeholder parity and common hardcoded text.
- In the PR, say that new translations are machine-written if no native speaker reviewed them.

## Web rules

- `web/` is plain HTML/CSS with no build step.
- All visual values come from the tokens in `DESIGN.md` (colors, typography, rounded, spacing,
  components). Don't invent new values.
- Check both light and dark appearances.
- If the app UI changes visibly, refresh the screenshots in `web/assets/`.

## Hard rules

- **Never commit secrets:** Apple ID / notary credentials, the Sparkle EdDSA private key (lives in
  the login keychain), or the gitignored `Scripts/sparkle-public-key`.
- Don't change `LICENSE` (GPLv3), the app name, or the bundle ID `com.suriyaprakhash.slotnr`.
- Don't bump `APP_VERSION` in `Scripts/config.sh` as part of a feature PR — release versioning is a
  maintainer action at release time. (`APP_BUILD_NUMBER` is derived from the build timestamp, so it
  never needs a manual bump.)
- Don't create tags, run `make notarize` / `make release`, delete branches, or force-push.
- Keep `main` clean: work on a feature branch and never commit straight to `main` (branch
  protection enforces this for non-owners).
- When behavior, commands, or structure change, update the README in the same PR.

## Commit and branch conventions (match the existing history)

- Branch names: `feature/<kebab-case>`, `fix/<kebab-case>`, `docs/<kebab-case>`,
  `web/<kebab-case>`.
- Commit subjects: one line, start lowercase, no trailing period, under 72 characters —
  e.g. `added sparkle for auto update tracking`, `fixed small icons`.
- One logical change per commit; no type prefixes; merge messages are created by GitHub.
- PR titles: `Feature/<kebab-case>`, `Fix/<kebab-case>`, `Docs/<kebab-case>`, or
  `Web/<kebab-case>` (branch name, first word capitalized).
- PRs target `main` and are merged with GitHub's merge commit (no squash or rebase).

## Issue triage runbook

When asked to handle or triage an issue:

1. **Check it is actionable.** If it is missing the macOS version, Slotnr version, reproduction
   steps, or expected vs. actual behavior, reply asking for exactly what is missing and add the
   `question` label. Leave it open; nudge once after about a week, then close it as stale.
2. **Apply exactly one primary label:**
   - `bug` — broken behavior.
   - `enhancement` — new or improved behavior.
   - `documentation` — a docs/README fix.
   - `accessibility` — macOS Accessibility permission behavior (detection, prompting, re-asking).
   - `question` — needs discussion.
   Plus optional qualifiers: `good first issue`, `help wanted`.
3. **Assign a milestone:**
   - Next minor version milestone — bug fixes and small enhancements.
   - Following minor version milestone — larger features.
   - Major version milestone — breaking changes / major redesigns.
   - None for `question`, `invalid`, `wontfix`, or `duplicate`.
4. **`good first issue` criteria:** self-contained, roughly one feature area, clear acceptance
   criteria, and no signing/notary credentials required. Pair it with `help wanted` when
   actively looking for a contributor.
5. **Close properly:** duplicates — close with a pointer to the original issue; invalid/wontfix —
   close with a one-line reason.
6. **Reply format:** acknowledge the report → state the label and milestone → one concrete next
   step.

## PR review runbook

When asked to review a PR:

1. **Hygiene:** branch name and PR title follow the conventions; `Closes #N` is present when an
   issue exists.
2. **Build and tests:** `make build` and `make reg-test` must pass — run them locally or confirm
   the author did (there is no CI gate on PRs at present).
3. **Code:**
   - Layering respected (Managers / Models / UI).
   - No hardcoded app name, version, or bundle ID (use `config.sh` / `AppSettings`).
   - UserDefaults and `slots.json` persistence stay in sync.
   - No collisions with the default keyboard shortcuts.
   - The Accessibility permission flow is not broken (unless that is the point of the PR).
   - No new SwiftPM dependencies without a note in the PR.
   - New or changed user-visible text follows the localization rules above.
4. **Tests:** new logic has tests in `Tests/SlotnrTests`; the suite stays serial.
5. **Web (if touched):** follows the `DESIGN.md` tokens, both light and dark checked, and
   screenshots in `web/assets/` refreshed if the UI visibly changed.
6. **Docs:** README updated when commands, behavior, or structure changed.
7. **Verdict:** approve, or request changes with specific inline comments that point at file and
   line.
8. **After merge:** confirm the linked issue closed and its milestone matches where the PR
   landed; move it if not.

## Release runbook (only when explicitly asked)

1. Bump `APP_VERSION` in `Scripts/config.sh` and set `SHOW_BETA_NOTICE` appropriately. The build
   number (`APP_BUILD_NUMBER` / `CFBundleVersion`) is derived from the current UTC timestamp, so it
   never needs a manual bump.
2. `make notarize` — rebuild, sign, notarize, and staple the DMG.
3. `NOTES="What changed" make release` — the script creates the tag from `APP_VERSION`, signs the
   Sparkle appcast, and publishes the DMG, ZIP, and appcast to GitHub Releases.
4. Prereleases (e.g. `1.0.0-rc.1`) cannot be published as Sparkle updates.
5. Never commit notary credentials or the Sparkle private key.

## Support and attribution

- Product site: slotnr.suriyaprakhash.com; support: buymeacoffee.com/suriyaprakhash or
  contact@suriyaprakhash.com.
- Don't invent testimonials, biography, or product claims — see `PRODUCT.md` for what is real.
