# Slotnr

[Slotnr](https://slotnr.suriyaprakhash.com) is an **open source** native macOS app for slotting window layouts and recalling them whenever you need them again. Snap windows into a layout, save it as one of up to 25 slots, and recall that exact layout with one click (or a keyboard shortcut) — restoring every window's app and position. It is built with Swift, SwiftUI, AppKit, and macOS Accessibility APIs.

| Light mode | Dark mode |
| --- | --- |
| ![Slotnr workspace dashboard in light mode](web/assets/slotnr-light.png) | ![Slotnr workspace dashboard in dark mode](web/assets/slotnr-dark.png) |

Requires **macOS 13 or later**.

## Features

### Snap and tile windows

- Snap the target window to halves, quarters, thirds, two-thirds, center, or the full usable display area.
- Uses the selected window's display and respects the Dock, menu bar, and configured window gap.
- Remembers each window's original frame. Selecting the same snap zone again toggles it back; use Restore to return to its original position and size.
- Includes a Quick Snap Studio with a visual layout preview.

### Save and recall workspaces

- Save up to 25 desktop layouts, including each window's app and position.
- Search saved layouts by name or app, drag to reorder, and hover over a layout to see its saved windows, date, and display resolution.
- Choose a target window from the dashboard's **Select Target Window** strip, then snap or restore that window.
- Recall a layout with one click. If **Launch closed apps when recalling a layout** is enabled in Settings, Slotnr opens saved apps that are not running.
- Layouts are stored in UserDefaults and in `~/Library/Application Support/Slotnr/slots.json`.

### Menu bar and keyboard shortcuts

Slotnr's menu bar popover provides quick access to saved workspaces and window snapping. Keyboard shortcuts are available for slots 1–9; slots 10–25 can be saved and recalled from the dashboard or menu bar.

| Shortcut | Action |
| --- | --- |
| `⌃⌥1` through `⌃⌥9` | Recall slot 1 through 9 |
| `⌃⌥⇧1` through `⌃⌥⇧9` | Save the current layout to slot 1 through 9 |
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

## Website

The single-page website lives in [`web/`](web/) and is deployed to the `gh-pages` branch by GitHub Actions. Push a change to `web/` on the `web` branch or run the **Deploy website to gh-pages** workflow manually.

In repository settings, choose **Settings → Pages → Build and deployment → Deploy from a branch**, then select `gh-pages` and `/(root)`. The site is configured for `slotnr.suriyaprakhash.com`; point the `slotnr` DNS record to `suriyaprakhash.github.io` with a CNAME record, set the custom domain in **Settings → Pages**, and enable HTTPS when available.

## Project layout

- `Sources/Slotnr/Managers/` — accessibility, desktop/Spaces discovery, window positioning, saved layouts, and shortcuts.
- `Sources/Slotnr/Models/` — snap zones, layout models, and window history.
- `Sources/Slotnr/UI/` — dashboard, menu bar, snap controls, and HUD.
- `Resources/` — app metadata and entitlements.
- `Scripts/` — icon generation, app bundling, and DMG packaging.

## About

Slotnr is developed by **Suriya Prakhash Deenadayalan** and is open source under the [GNU General Public License v3.0](LICENSE) (GPLv3). See [slotnr.suriyaprakhash.com](https://slotnr.suriyaprakhash.com/) for more information and updates.

## Support

If you find this project helpful, consider buying me a coffee!

[![Buy Me A Coffee](https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png)](https://buymeacoffee.com/suriyaprakhash)

