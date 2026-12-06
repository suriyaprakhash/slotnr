# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Assumption for this surface: macOS users who want to arrange application windows and restore familiar desktop setups quickly.

## Product Purpose

Slotnr is a native macOS app for snapping windows into useful positions and saving desktop layouts so they can be recalled later. This project also needs a public web page that explains the app and how to build it.

## Positioning

Slotnr combines window snapping with saved, reusable multi-app desktop layouts.

## Operating Context

The app runs on macOS 13 or later and uses macOS Accessibility permission to read and move windows belonging to other apps. The requested public page will be hosted with GitHub Pages at slotnr.suriyaprakhash.com.

## Capabilities and Constraints

Confirmed app capabilities include snapping windows to common screen zones, restoring original window geometry, saving up to 25 layouts, recalling them from the dashboard, and keyboard shortcuts for slots 1–9. A setting can launch closed apps when recalling a layout. The app is free and open source under GPLv3, and is built with Swift, SwiftUI, AppKit, and macOS Accessibility APIs. The page offers both a download from the latest GitHub release and instructions to build from source; it discovers the release DMG dynamically rather than hard-coding a version.

## Brand Commitments

Preserve the product name Slotnr. The developer is Suriya Prakhash Deenadayalan. The Slotnr project site is slotnr.suriyaprakhash.com; use suriyaprakhash.com for developer attribution. Do not invent additional biography.

## Evidence on Hand

The repository README documents app features, requirements, permissions, and `make build`, `make dmg`, and `make run` commands. The app icon and logo mark are in `Resources/AppIcon.icns` and `Sources/Slotnr/UI/DesignComponents.swift`; the supplied screenshots of snapped windows are `web/assets/slotnr-light.png` and `web/assets/slotnr-dark.png` (light and dark appearance). GitHub Releases publishes a `Slotnr.dmg` asset; the page resolves it from the latest release. App support links are `https://buymeacoffee.com/suriyaprakhash` and `mailto:contact@suriyaprakhash.com?subject=Slotnr%20feedback`. No testimonials or customer claims are available.

## Product Principles

- Make window placement and workspace recall quick to understand.
- Explain the Accessibility permission in plain language.
- Keep download and build instructions truthful about the available distribution path.
- Distinguish the native macOS app from its web landing page.
