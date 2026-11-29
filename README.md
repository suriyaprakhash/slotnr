# Slotnr

Slotnr is a native macOS app for snapping windows and saving unlimited desktop workspace layouts. It is built with Swift, SwiftUI, AppKit, and macOS Accessibility APIs.

Requires **macOS 13 or later**.

## Features

### Snap and tile windows

- Snap the target window to halves, quarters, thirds, two-thirds, center, or the full usable display area.
- Uses the selected window's display and respects the Dock, menu bar, and configured window gap.
- Remembers each window's original frame. Selecting the same snap zone again toggles it back; use Restore to return to its original position and size.
- Includes a Quick Snap Studio with a visual layout preview.

### Save and recall workspaces

- Save as many desktop layouts as you need, including each window's app and position.
- Search saved layouts by name or app, drag to reorder, and hover over a layout to see its saved windows, date, and display resolution.
- Choose a target window from the dashboard's **Select Target Window** strip, then snap or restore that window.
- Recall a layout with one click. If **Launch closed apps when recalling a layout** is enabled in Settings, Slotnr opens saved apps that are not running.
- Layouts are stored in UserDefaults and in `~/Library/Application Support/Slotnr/slots.json`.

### Menu bar and keyboard shortcuts

Slotnr's menu bar popover provides quick access to saved workspaces and window snapping. Keyboard shortcuts are available for the first eight slot IDs; additional layouts can be saved and recalled from the dashboard or menu bar.

| Shortcut | Action |
| --- | --- |
| `⌃⌥1` through `⌃⌥8` | Recall slot 1 through 8 |
| `⌃⌥⇧1` through `⌃⌥⇧8` | Save the current layout to slot 1 through 8 |
| `⌃⌥←` / `⌃⌥→` | Snap left / right half |
| `⌃⌥↑` or `⌃⌥↩` | Maximize the target window |
| `⌃⌥↓` | Restore the original window frame |
| `⌃⌥C` | Center the target window |

## Installation and permissions

To install a release DMG, open `build/Slotnr.dmg` and drag `Slotnr.app` into Applications. Then launch Slotnr.

Slotnr needs macOS Accessibility permission to read and move other apps' windows. If permission is missing, Slotnr opens the relevant System Settings page. Enable Slotnr under **Privacy & Security → Accessibility** (the permission may be grouped under **Device Control & Data Access** on some macOS versions). Slotnr checks the existing permission and does not ask you to enable it again when macOS already trusts the app.

Builds from this repository are ad-hoc signed. macOS may treat a new build as a different Accessibility identity and ask for permission again; a stable Developer ID signing identity is needed to avoid that behavior across builds.

## Build from source

```bash
# Build the native app bundle
make build

# Create build/Slotnr.dmg
make dmg

# Build and launch the app
make run
```

## About

Slotnr is developed by **Suriya Prakhash Deenadayalan** and is distributed under the [MIT License](LICENSE). See [slotnr.suriyaprakhash.com](https://slotnr.suriyaprakhash.com) for more information and updates.

## Website

The single-page website lives in [`web/`](web/) and is deployed to the `gh-pages` branch by GitHub Actions. Push a change to `web/` on the `web` branch or run the **Deploy website to gh-pages** workflow manually.

In repository settings, choose **Settings → Pages → Build and deployment → Deploy from a branch**, then select `gh-pages` and `/(root)`. The site is configured for `slotnr.suriyaprakhash.com`; point the `slotnr` DNS record to `suriyaprakhash.github.io` with a CNAME record, set the custom domain in **Settings → Pages**, and enable HTTPS when available.

## Publishing a release

Run the **Publish release** workflow from the Actions tab and enter the tag to publish. Before running it, update `CFBundleShortVersionString` in `Resources/Info.plist` to the intended version; the workflow rejects a tag that does not match it. Tags with a prerelease suffix (for example, `v1.0.0-rc.1`) are published as prereleases; a stable tag (for example, `v1.0.0`) is published as a regular release. The workflow builds `build/Slotnr.dmg`, asks for approval in the `create-release-tag` environment before creating the tag, and then asks for a separate approval in the `publish-release` environment before publishing the DMG with GitHub-generated release notes.

To require those approvals, create both environments under **Settings → Environments** and configure required reviewers for each. The workflow will pause at each environment until a reviewer approves it.

## Project layout

- `Sources/Slotnr/Managers/` — accessibility, desktop/Spaces discovery, window positioning, saved layouts, and shortcuts.
- `Sources/Slotnr/Models/` — snap zones, layout models, and window history.
- `Sources/Slotnr/UI/` — dashboard, menu bar, snap controls, and HUD.
- `Resources/` — app metadata and entitlements.
- `Scripts/` — icon generation, app bundling, and DMG packaging.
