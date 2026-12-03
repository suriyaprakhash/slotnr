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

Confirmed app capabilities include snapping windows to common screen zones, restoring original window geometry, saving and recalling layouts, menu-bar access, and keyboard shortcuts. The app is built with Swift, SwiftUI, AppKit, and macOS Accessibility APIs. The visitor path confirmed for this page is building the app from source; no published GitHub release is currently listed.

## Brand Commitments

Preserve the product name Slotnr. The developer is Suriya Prakhash Deenadayalan. The Slotnr project site is slotnr.suriyaprakhash.com; use suriyaprakhash.com for developer attribution. Do not invent additional biography.

## Evidence on Hand

The repository README documents app features, requirements, permissions, and `make build`, `make dmg`, and `make run` commands. The app icon and logo mark are in `Resources/AppIcon.icns` and `Sources/Slotnr/UI/DesignComponents.swift`; the supplied screenshots of snapped windows are `web/assets/slotnr-light.png` and `web/assets/slotnr-dark.png` (light and dark appearance). No testimonials, customer claims, or published binary releases are available.

## Product Principles

- Make window placement and workspace recall quick to understand.
- Explain the Accessibility permission in plain language.
- Keep download and build instructions truthful about the available distribution path.
- Distinguish the native macOS app from its web landing page.
