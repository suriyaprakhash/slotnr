# Slotnr

[Slotnr](https://slotnr.suriyaprakhash.com) is an **open source** native macOS app for slotting window layouts and recalling them whenever you need them again. Snap windows into a layout, save it as one of up to 25 slots, and recall that exact layout with one click (or a keyboard shortcut) — restoring every window's app and position. It is built with Swift, SwiftUI, AppKit, and macOS Accessibility APIs.

![Slotnr workspace dashboard in light mode](web/assets/slotnr-light.png)

Requires **macOS 13 or later**.

## Contents

- [Features](#features)
  - [Snap and tile windows](#snap-and-tile-windows)
  - [Save and recall workspaces](#save-and-recall-workspaces)
  - [Custom layouts](#custom-layouts)
  - [App metrics](#app-metrics)
  - [Menu bar and keyboard shortcuts](#menu-bar-and-keyboard-shortcuts)
- [Project layout](#project-layout)
- [Installation and permissions](#installation-and-permissions)
- [Local development](#local-development)
- [Publishing a release](#publishing-a-release)
  - [One-time setup](#one-time-setup)
  - [Each release](#each-release)
- [Website](#website)
- [Contributing](#contributing)
- [About](#about)
- [Support](#support)

## Features

### Snap and tile windows

- Snap the target window to halves, quarters, thirds, two-thirds, center, or the full usable display area.
- Uses the selected window's display and respects the Dock, menu bar, and configured window gap.
- Press **⌃⌥⇧A** to arrange movable, resizable windows on the active window's display and current desktop in a grid. The grid uses the available area and configured window gap; hidden, minimized, full-screen, and unsupported windows are not moved. Apps can enforce minimum window sizes, so some windows may not fit. Each moved window can be restored individually.
- Remembers each window's original frame. Selecting the same snap zone again with a button or shortcut toggles it back (dropping a dragged window always snaps it); use Restore to return to its original position and size.
- Hold Option while dragging a window by its title bar or toolbar to show snap zones (this is the default activation key). Move over a position in the icon grid to preview it, then release the mouse while holding Option to snap the dragged window. Tap Shift to cycle between the basic grid and enabled, saved Designer layouts; releasing Option cancels the preview. **Show only custom layouts** also hides the basic grid when a saved custom layout has zones. If Option-click opens a context menu, start dragging before pressing the key. If the activation keys include Option and you start the drag on a background window, macOS hides the app you were using; Slotnr brings it back once the drag starts. The same section sets how strongly the screen and the hovered zone are blurred (70% and 100% by default) and whether the layout and zone names appear at the top of the screen. Reset buttons there and under **Settings → Shortcuts** restore the default overlay appearance and shortcut keys. Turn drag snapping on or off under **Settings → Snapping & Layouts**, and change its modifier keys under **Settings → Shortcuts**. The layout-change key must be different from the activation key; change it first if you want to use it for activation.
- On macOS versions with built-in window tiling, use **Open System Settings** under **Snapping & Layouts** to open **Desktop & Dock → Windows**; the panel under **Drag to snap** shows whether each macOS option is on or off. Slotnr's drag to snap stays off until macOS drag tiling at the screen edges, at the menu bar, and with the Option key is all turned off; buttons and shortcuts keep working. Slotnr does not change system settings.

The dashboard has two tabs: **Workspace** for snapping and saved layouts, and
**Settings** for app preferences. When Settings is open, the left pane lists
General & Startup, Snapping & Layouts, Workspace Recall Behavior, Shortcuts,
Appearance & Language, Updates, Privacy & Analytics, and About Slotnr, in that
order. Search the settings from the sidebar to find matching controls grouped
under their section. All shortcut and modifier key controls, including the
drag-to-snap keys, are grouped under Shortcuts.
General & Startup also has separate, confirmation-protected actions to clear all
saved Workspace slots or Designer layouts without changing other preferences.
The optional **Designer** tab appears after it is enabled in Settings.
The optional **Metrics** tab can be enabled in General & Startup; it is off by default.
Launch at login is enabled by default for new installations; macOS may require approval in Login Items. Existing installations are not automatically re-enabled.
The dashboard opens within the available screen space and rearranges its Workspace
and Designer controls as the window is resized; scrolling remains available when
content does not fit.

### Save and recall workspaces

- Save up to 25 desktop layouts, including each window's app and position.
- Each saved slot shows clickable monitor-name and logical-resolution tags; select a tag to filter the slots by that display or resolution. Older slots are matched to connected monitors by saved resolution when possible; otherwise their saved resolution remains visible without a monitor name. This is identification only; recalling on a different display does not automatically scale window positions.
- Search saved layouts by name, app, monitor, or resolution, drag to reorder (which updates slot numbers and shortcuts), and hover over a layout to see its saved windows, date, and display resolution.
- The workspace preview shows the selected display's logical resolution and follows its aspect ratio, including portrait and ultrawide screens; hovering a saved layout uses its saved display dimensions when available.
- Under **Settings → Appearance & Language**, choose whether previews show up to 8, 16, 32, or 64 windows (default 8). Optionally enable **Show window layers** to separate overlapping windows in the live desktop preview; this is a visualization and does not change window positions. Detected windows are still subject to the app's normal window filters.
- Choose a target window from the dashboard's **Select Target Window** strip; Slotnr switches to that desktop, moves its window there, and selects the app window for snapping or restoring.
- Snap and restore controls are enabled only when the target window is on a current desktop. If it is elsewhere, switch to its desktop first; Slotnr will not move the target window across Spaces to snap it.
- Recall a layout with one click. If **Launch closed apps when recalling a layout** is enabled in Settings, Slotnr opens saved apps that are not running.
- If a layout was saved at a resolution that none of your connected screens has now, Slotnr warns you before moving or closing anything and lets you **Recall Anyway** or cancel.
- When Slotnr is visible, activating another app window on the current desktop moves the dashboard there, brings Slotnr forward, and selects that window as the snap target. Stale activation events and windows on other desktops are ignored, so switching to an empty desktop does not pull Slotnr back to the previously selected app. Hidden Slotnr windows do not move or reopen.
- Layouts are stored in UserDefaults and in `~/Library/Application Support/Slotnr/slots.json`.

### Custom layouts

- The Designer is off by default. Enable it in **Settings → Snapping & Layouts**; basic snapping and shortcuts remain available. Its tab stays disabled until Accessibility permission is granted.
- Choose a preset resolution or enter a custom width and height, in landscape or portrait. Select a connected monitor to use its current resolution, choosing points or pixels when they differ; this updates the selected layout's draft without binding it to that monitor or changing display settings. Create multiple named layouts for the same resolution. Use a quick grid as a starting point, add or split zones, and drag zones or their corners to move or resize them. Double-click a zone to split it vertically. Set a gap from 0 to 64 px for each layout; new layouts start with the current global gap, while older layouts use the global gap until changed. Select a saved layout in the left pane to edit it; use **Update resolution** to apply manually entered dimensions to the draft. Rename the layout and choose **Save changes** to override the saved layout. Drafts remain available while the app runs but are lost when it quits.
- In Workspace or the Quick Menu, choose a zone from a saved layout in **Snap & Tile Focused Window**. The zone scales to the focused window's current display and respects its usable area and the layout's gap. Click the same zone again or use Restore to return to the original frame. When Designer is disabled, only basic snap controls are shown. Turn on **Show only custom layouts** in Settings to hide the basic snap buttons in Workspace and the Quick Menu (Restore stays) and the basic drag grid; this needs at least one saved layout.
- The preview shows each zone's percentage and rounded dimensions after the gap is applied to the selected reference resolution. Actual snapped dimensions depend on the target display's usable area. Select a zone beneath the canvas to choose its color and adjust its position and size with sliders; color changes are saved with the layout.
- Custom layouts are stored in versioned `~/Library/Application Support/Slotnr/designer.json`. Older profile-based layouts are converted using their saved monitor dimensions, with a `designer.v1-backup.json` backup created before the first save. Version 2 layouts are also backed up as `designer.v2-backup.json` before being saved with zone colors. Slotnr refuses to overwrite an unreadable, unsupported, or externally changed designer file. Workspace layouts and custom layout templates can be exported as JSON and imported from JSON in their respective sidebar sections; imports merge layouts and validate the file format and contents. The actions can be enabled or disabled from **Snapping & Layouts** in Settings.

### App metrics

Enable **Metrics** in **Settings → General & Startup**. The left pane lists running apps, followed by apps that appear only in the activity history; search by app name or bundle ID and select an app to see its details. Running apps show CPU, memory (footprint), GPU, window count, time since launch, desktop locations, and live CPU, memory and GPU graphs. Graphs cover the last 5 minutes while the tab is visible and are not saved. Values include helper processes on a best-effort basis: attribution relies on undocumented macOS information, so some helpers may be missed. GPU use also comes from undocumented driver counters and is shown as unavailable on Macs that don't report it. CPU can exceed 100%.

**Slot usage** shows whether the app's focused window currently matches a snap zone, a Designer zone or a saved slot, and how much of the screen it covers. This needs Accessibility permission. With activity tracking on, it also shows the share of active time spent in a slot, average screen coverage, and average CPU, memory and GPU in and out of slot. These are correlations, not evidence that a slot changes resource use. Frames produced by auto-align are not counted as slots.

Separately enable **Track active app time** in **Settings → Privacy & Analytics** to estimate foreground app usage while Slotnr is running. Recording pauses when the Metrics tab is disabled, after five minutes without input, and while the Mac sleeps or its screen is locked. Activity is sampled every few seconds, so durations and averages are approximate. The history is stored locally in Slotnr's preferences, is not sent as analytics, and can be cleared in Settings. Set its retention from 1 to 365 days; the default is 30. Tracking does not include time before it was enabled or while Slotnr was closed.

### Menu bar and keyboard shortcuts

Slotnr's menu bar popover provides quick access to saved workspaces and window snapping. Snapping needs Slotnr to be running, so **Keep snapping after Quit** (Settings → General & Startup, on by default) makes **Quit** close the window and Dock icon while shortcuts and drag snapping keep working. Use **Quit Completely** (⌥⌘Q, or from the menu bar icon) to stop Slotnr. Keyboard shortcuts are available for slots 1–9; slots 10–25 can be saved and recalled from the dashboard or menu bar.
Change modifier keys for recall, capture, window snapping, and drag-to-snap (activation and layout cycling) in **Settings → Shortcuts**. The action keys remain fixed. macOS or another app may reserve a chosen shortcut; if registration fails, Slotnr keeps the previous setting.
Choose **System**, **Light**, or **Dark** appearance in Settings.

The interface is available in 14 languages; choose one from **Settings → Appearance & Language → Language**:

| Language | Code |
| --- | --- |
| System Default | `en` |
| Arabic (العربية) | `ar` |
| Chinese (中文) | `zh` |
| English | `en` |
| French (Français) | `fr` |
| German (Deutsch) | `de` |
| Hindi (हिन्दी) | `hi` |
| Japanese (日本語) | `ja` |
| Kannada (ಕನ್ನಡ) | `kn` |
| Malayalam (മലയാളം) | `ml` |
| Portuguese (Português) | `pt` |
| Russian (Русский) | `ru` |
| Spanish (Español) | `es` |
| Tamil (தமிழ்) | `ta` |
| Telugu (తెలుగు) | `te` |

**System Default** currently uses English. Translations live in `Resources/<code>.lproj/Localizable.strings`. To add UI text, add the same key and matching format placeholders to all 14 tables, then use `LocalizationManager.localizedString` in the app.

The default shortcuts are:

| Shortcut | Action |
| --- | --- |
| `⌃⌥1` through `⌃⌥9` | Recall slot 1 through 9 |
| `⌃⌥⇧1` through `⌃⌥⇧9` | Save the current layout to slot 1 through 9 |
| `⌃⌥←` / `⌃⌥→` | Snap left / right half |
| `⌃⌥↑` or `⌃⌥↩` | Maximize the target window |
| `⌃⌥↓` | Restore the original window frame |
| `⌃⌥C` | Center the target window |
| `⌃⌥⇧A` | Auto-align windows on the active window's display (fixed shortcut) |

## Project layout

- `Sources/Slotnr/Managers/` — accessibility, desktop/Spaces discovery, window positioning, saved layouts, and shortcuts.
- `Sources/Slotnr/Models/` — snap zones, layout models, and window history.
- `Sources/Slotnr/UI/` — dashboard, menu bar, snap controls, and HUD.
- `Tests/SlotnrTests/` — settings, persistence, geometry, desktop selection, shortcuts, metrics, and window history tests.
- `Resources/` — app metadata, entitlements, the Firebase configuration (`GoogleService-Info.plist`), and the DMG installation note.
- `Scripts/` — `config.sh` (all app-specific build values), icon generation, app bundling, DMG packaging, and notarization.
- [`SECURITY.md`](SECURITY.md) — supported versions and private vulnerability reporting.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) / [`AGENTS.md`](AGENTS.md) — contribution guide and the runbooks used for issue triage, PR review, and releases.

## Installation and permissions

To install a release DMG, open `build/Slotnr.dmg` and drag `Slotnr.app` into Applications. Then launch Slotnr.

On first launch, Slotnr presents a short setup flow for Accessibility, optional drag snapping and Designer layouts, macOS window tiling, and anonymous analytics. You can close the Accessibility prompt and enable it later without losing the rest of the setup; the app checks whether macOS already trusts it before asking again.

Installed releases check GitHub Releases for updates automatically, at launch and then every 24 hours while running. Turn **Automatic updates** off in Settings to stop checking for and installing updates in the background, or choose **Check Now** in Settings (or **Slotnr → Check for Updates…**) to check manually. Sparkle verifies each downloaded app archive with an EdDSA signature before installing it.

Slotnr needs macOS Accessibility permission to read and move other apps' windows. Whenever Slotnr launches without that permission, it shows an onboarding popup that explains this and links to the relevant System Settings page; you can close the popup to skip it until the next launch. Enable Slotnr under **System Settings → Privacy & Security → System & App Protection Override** (macOS 27.3 and above, where the per-app toggles live going forward; on earlier versions it is listed under **Device Control and Data Access**). Slotnr checks the existing permission and does not ask you to enable it again when macOS already trusts the app.

Local development builds are ad-hoc signed, so macOS may treat each new build as a different Accessibility identity and ask for permission again. Release builds (see [Publishing a release](#publishing-a-release)) use a stable Developer ID signature, so permissions persist across updates.

Slotnr collects usage analytics through Google Analytics for Firebase and sends no other telemetry. The Firebase project configuration lives in [`Resources/GoogleService-Info.plist`](Resources/GoogleService-Info.plist). No personal information is collected; users can turn analytics off at any time in **Settings → Privacy & Analytics**, which disables collection immediately.

## Local development

These targets build locally with an ad-hoc signature; they do not notarize or publish anything. A local DMG may be rejected by Gatekeeper. Local builds can prompt for Accessibility permission again after rebuilding.

```bash
make build    # Build build/Slotnr.app
make run      # Build and launch build/Slotnr.app
make reg-test # Run the test suite (swift test -j 1)
make dmg      # Build the app and create an ad-hoc-signed build/Slotnr.dmg
make clean    # Remove build/ and the temporary DMG staging directory
```

`make reg-test` needs the full Xcode toolchain. If `xcode-select` points at the Command Line Tools, the tests fail with a `TestingMacros` plugin error; fix it with `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`.

When `SPARKLE_PUBLIC_KEY` is not configured, update checks are disabled in the built app. This is expected for ordinary local development.

## Publishing a release

Publishing uses a Developer ID-signed app and DMG, notarizes and staples the DMG so Gatekeeper accepts it, then uploads the DMG and Sparkle update assets to GitHub Releases. It is separate from the local `make build`, `make run`, and `make dmg` workflow.

### One-time setup

Store your Apple notary credentials in the keychain. You need an app-specific password for your Apple ID (create one at [appleid.apple.com](https://appleid.apple.com)) and the team ID from your Developer ID certificate:

```bash
xcrun notarytool store-credentials "notarize" \
    --apple-id you@example.com \
    --team-id <TEAM_ID>
```

Before the first release with Sparkle updates, generate an EdDSA keypair once. Sparkle stores the private key in your macOS login keychain:

```bash
make sparkle-keys
```

Keep the private key in your login keychain; do not commit or share it. Save the public key printed by `make sparkle-keys` as the only line in `Scripts/sparkle-public-key`. This local file is ignored by Git and read by [`Scripts/config.sh`](Scripts/config.sh); setting `SPARKLE_PUBLIC_KEY` in the environment overrides it. The notary credentials and Sparkle key only need to be configured once.

Before publishing, authenticate GitHub CLI with an account that has permission to create releases in this repository:

```bash
gh auth login
gh auth status
```

### Each release

A release is three steps: update the version, place the Firebase config, then build and publish.

#### 1. Update the version

Set the version and beta-notice flag in [`Scripts/config.sh`](Scripts/config.sh), the single source of truth for these values:

```bash
APP_VERSION="${APP_VERSION:-X.Y.Z}" # Set to the next stable version
SHOW_BETA_NOTICE="${SHOW_BETA_NOTICE:-false}"
```

Replace `X.Y.Z` with the next **stable** version. You do not set the build number: `Scripts/config.sh` derives it automatically from the current UTC time in `YYYY.MMDD.HHMMSS` form, so every build gets a build number that is always newer than the last. `make notarize` rebuilds the app and writes `APP_VERSION` to `CFBundleShortVersionString` and the derived build number to `CFBundleVersion` in the built app's `Info.plist`. Slotnr reads the short version from that bundle for its in-app version display. `SHOW_BETA_NOTICE=false` is also stamped into the built app, hiding the beta notice.

If you ever need to pin a specific build number, export `APP_BUILD_NUMBER` before building and that value wins over the timestamp.

The app name, version, bundle ID, signing identity, and notary team ID live in [`Scripts/config.sh`](Scripts/config.sh) — the single place to edit them, or to retarget this `Makefile` + `Scripts/` folder at a different app (any value can also be overridden from the environment, e.g. `APP_NAME=OtherApp make dmg`).

#### 2. Place the Firebase config

Download `GoogleService-Info.plist` from the Firebase console (Project settings → Your apps) and save it to `Resources/GoogleService-Info.plist`. This file is gitignored and never committed. Local development builds run fine without it (the app simply has no analytics), but a release requires it, so place it on the release machine before running `make notarize`.

#### 3. Build and publish

```bash
make notarize  # Rebuild, sign, notarize, and staple the DMG
make release   # Publish the DMG, Sparkle-signed ZIP, and appcast to GitHub
```

`make release` creates the GitHub tag from `APP_VERSION` and generates the Sparkle appcast from the built app archive. Sparkle checks that appcast for a newer build number (`CFBundleVersion`) before offering an update; because the timestamp-based build number always increases, existing installations recognize every new build as an update. Prerelease versions (such as `1.0.0-rc.1`) cannot be published as Sparkle updates.

`make release` requires `gh` to be authenticated for the repository and the Sparkle private key to be available in the login keychain. Provide release notes with `NOTES="What changed" make release`; otherwise GitHub-generated notes are used. The appcast URL is the latest stable GitHub release's `appcast.xml`, and the update ZIP URL points to that release's assets, so prereleases are not served by this feed.

For CI or script use, notary credentials can also come from the environment: `NOTARY_APPLE_ID=… NOTARY_APP_PASSWORD=… NOTARY_TEAM_ID=… make notarize`.

The Sparkle public key is read from the ignored `Scripts/sparkle-public-key` file or the `SPARKLE_PUBLIC_KEY` environment variable.

## Website

The single-page website lives in [`web/`](web/) and is deployed to the `gh-pages` branch by GitHub Actions. Push a change to `web/` on the `web` branch or run the **Deploy website to gh-pages** workflow manually.

The website's product and design context is documented in the root [`PRODUCT.md`](PRODUCT.md) and [`DESIGN.md`](DESIGN.md). They stay at the root because Impeccable automatically loads these files from there; moving them into `web/` would prevent that context from loading.

In repository settings, choose **Settings → Pages → Build and deployment → Deploy from a branch**, then select `gh-pages` and `/(root)`. The site is configured for `slotnr.suriyaprakhash.com`; point the `slotnr` DNS record to `suriyaprakhash.github.io` with a CNAME record, set the custom domain in **Settings → Pages**, and enable HTTPS when available.

## Contributing

Contributions are welcome — bug reports, feature requests, and pull requests. [CONTRIBUTING.md](CONTRIBUTING.md) covers setup, branching, commit, and PR conventions, and [AGENTS.md](AGENTS.md) documents the project structure plus the runbooks used for issue triage, PR review, and releases.

## About

Slotnr is developed by **Suriya Prakhash Deenadayalan** and is open source under the [GNU General Public License v3.0](LICENSE) (GPLv3). See [slotnr.suriyaprakhash.com](https://slotnr.suriyaprakhash.com/) for more information and updates. Behavior in this project is guided by the [Code of Conduct](CODE_OF_CONDUCT.md).

## Support

If you find this project helpful, consider buying me a coffee!

[![Buy Me A Coffee](https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png)](https://buymeacoffee.com/suriyaprakhash)

