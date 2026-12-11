---
version: 1
slug: "web-index-html"
primary_target: "web/index.html"
related_targets: []
---

## Scope and visitor mode

The single-page public website in `web/` is a Persuade surface. It introduces Slotnr, explains its main value, and helps visitors download the latest release or build from source.

## Audience and job

Mac users who want to arrange application windows and restore familiar desktop setups should quickly understand what Slotnr does and how to get it.

## Action and proof

Primary action: download the DMG from the latest GitHub release. Make free use and GPLv3 open-source status prominent, while keeping source-build instructions available. The real Slotnr screenshot showing a side-by-side snapped layout is the product proof. Explain the required macOS Accessibility permission before visitors install.

## Constraints

Keep the page static and deployable from `web/` with GitHub Pages. Resolve the latest `Slotnr.dmg` from GitHub Releases without hard-coding a version, and fall back to the releases page if the asset cannot be loaded. Keep the sole release-download action in the hero; provide a GitHub source-build path in the getting-started section and place the shared App Store explanation beneath it. Describe the app accurately: up to 25 saved layouts, shortcuts for slots 1–9, and optional launching of closed apps when restoring. Explain briefly that App Sandbox can limit the cross-app window access Slotnr relies on, while clarifying that the permission itself does not automatically rule out Mac App Store distribution; note that direct releases are Developer ID-signed and notarized. Present “Completely free” and “Open source · GPLv3” as a typographic pair rather than bullets; put the macOS 13+ requirement beside the build instructions. Use the existing Buy Me a Coffee URL, the Just-a-Thanks URL (`https://justathanks.com/suriyaprakhash`), and the feedback email from the app; the footer always shows both support links, leading with Just-a-Thanks for visitors browsing from India (detected client-side via a free IP geolocation lookup, silently falling back to the default order on failure) and with Buy me a coffee for everyone else. Retain the cool blue, navy, and neutral palette and use the real app screenshot. Keep developer attribution quiet and link Suriya Prakhash Deenadayalan to `https://suriyaprakhash.com`.

## Chosen direction and memorable moment

Use a conventional product-website layout rather than simulated desktop or window chrome. A simple horizontal header leads into a two-column hero with a direct snap-and-layout promise, the sole dynamic release-download action, the free/open-source typographic pair, source-build access, and the real Slotnr dashboard screenshot. Below, show the GitHub source-build path followed by the shared Mac App Store explanation. Place the macOS requirement with the build instructions. The logo panes settle into place once; respect reduced-motion preferences. The footer includes support and feedback links.

## Unresolved decisions

None.
