---
name: Slotnr Web
description: A macOS-style single-page introduction to Slotnr window snapping and saved layouts.
colors:
  ink: "#172033"
  muted: "#586579"
  paper: "#fbfcfe"
  white: "#ffffff"
  blue: "#007aff"
  blue-deep: "#0069d9"
  blue-soft: "#edf6ff"
  desktop: "#111827"
  border: "#e6e9ef"
typography:
  display:
    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif'
    fontSize: "clamp(36px, 4vw, 48px)"
    fontWeight: 680
    lineHeight: 1.04
    letterSpacing: "-0.052em"
  headline:
    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif'
    fontSize: "clamp(24px, 2.8vw, 32px)"
    fontWeight: 650
    lineHeight: 1.15
    letterSpacing: "-0.04em"
  body:
    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif'
    fontSize: "15px"
    lineHeight: 1.65
  label:
    fontFamily: "ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace"
    fontSize: "10px"
rounded:
  sm: "7px"
  md: "9px"
  window: "13px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "18px"
  xl: "32px"
components:
  button-primary:
    backgroundColor: "{colors.blue}"
    textColor: "{colors.white}"
    rounded: "{rounded.sm}"
    padding: "0 14px"
    height: "38px"
  button-primary-hover:
    backgroundColor: "{colors.blue-deep}"
  button-secondary:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.sm}"
    padding: "0 14px"
    height: "38px"
  sidebar-active:
    backgroundColor: "{colors.blue}"
    textColor: "{colors.white}"
    rounded: "{rounded.sm}"
    padding: "0 11px"
    height: "38px"
---

# Design System: Slotnr Web

## Overview

**Creative North Star: "The Work Inside a Window"**

This system applies to the static website in `web/`, not the native SwiftUI app. The page frames an explanation of Slotnr inside familiar macOS window chrome: traffic lights, a title bar, a true sidebar, a content toolbar, and focused controls. The composition should feel like a useful desktop surface, not a generic marketing template.

Use the real Slotnr interface as evidence. System typography, cool neutral surfaces, crisp borders, and macOS blue keep the product legible while the outer desktop frame gives the page its own point of view. Keep the primary build action easy to find and the developer credit quiet.

**Key Characteristics:**
- A macOS window is the page's organizing structure.
- Real product imagery leads; interface details support the story.
- Cool neutrals and one clear blue action anchor the palette.
- The mobile layout preserves the app navigation as a compact horizontal strip.

## Colors

The palette pairs cool, readable surfaces with a restrained system-blue accent and a deep desktop frame.

### Primary
- **System Blue** (`#007aff`): Active navigation and the source-build action.
- **Blue Hover** (`#0069d9`): Hover state for the primary action.

### Neutral
- **Ink** (`#172033`): Main headings and high-priority text.
- **Muted Text** (`#586579`): Supporting copy and lower-priority labels.
- **Paper** (`#fbfcfe`): App-window surface.
- **White** (`#ffffff`): Main content and controls.
- **Soft Blue** (`#edf6ff`): Small permission and feature icon surfaces.
- **Desktop Navy** (`#111827`): The surrounding desktop.
- **Fine Border** (`#e6e9ef`): Dividers and quiet boundaries.

## Typography

**Display Font:** Apple system sans (`-apple-system`, BlinkMacSystemFont, Segoe UI, sans-serif)
**Body Font:** Apple system sans (`-apple-system`, BlinkMacSystemFont, Segoe UI, sans-serif)
**Label/Mono Font:** `ui-monospace`, SFMono-Regular, Menlo, Monaco, Consolas, monospace

**Character:** Compact, familiar system typography keeps the product interface credible. Tight negative tracking gives large headings a confident silhouette; monospace is reserved for code and tiny technical labels.

### Hierarchy
- **Display** (680, `clamp(36px, 4vw, 48px)`, 1.04 line-height, `-0.052em`): Landing-page headline.
- **Headline** (650, `clamp(24px, 2.8vw, 32px)`, 1.15 line-height, `-0.04em`): Feature and build-section headings.
- **Title** (600–650, 12–17px): Window title, feature names, and compact labels.
- **Body** (400, 11–15px, 1.5–1.65 line-height): Explanations and supporting copy; keep measures near 65ch where space allows.
- **Label** (400–600, 8–10px): Utility metadata, status, and code-adjacent labels.

## Layout

The desktop surface sits on a dark field and uses a centered app window capped at 1240px. At wide widths, a 220px sidebar sits beside the page content; at 980px and below it narrows to 176px while the hero becomes a vertical composition. At 680px and below, the page becomes edge-to-edge, navigation becomes a horizontal scrollable strip, and the hero and build instructions stack.

Use generous section padding on desktop and compact, consistent 18px mobile gutters. Keep the app title bar, section navigation, and content toolbar sticky so the page remains navigable while scrolling. Let feature rows and build instructions use simple separators rather than repeating generic cards.

## Elevation & Depth

Depth is restrained and structural: the app window is lifted from the desktop, the product screenshot sits slightly above its white surface, and controls use only a subtle shadow. Borders and tonal changes do most of the work.

### Shadow Vocabulary
- **App window** (`0 36px 90px rgba(0, 0, 0, 0.36), 0 3px 10px rgba(0, 0, 0, 0.16)`): Separates the framed site from the desktop background.
- **Product screenshot** (`0 16px 36px rgba(38, 68, 105, 0.15), 0 2px 6px rgba(38, 68, 105, 0.08)`): Gives the real dashboard image quiet focus.
- **Primary button** (`0 1px 2px rgba(2, 73, 143, 0.18)`): Minimal action-state depth.

## Shapes

The app window uses a 13px outer radius; controls and navigation use 7px corners, panels use 8–9px, and traffic lights remain circular. Favor 1px cool-gray boundaries. Keep clipping local to image and panel frames so sticky page chrome can remain visible during scroll.

## Components

### Buttons
- **Shape:** Compact 7px corners with a 38–40px minimum height.
- **Primary:** System Blue with white text; the central action is “Build from source.”
- **Secondary:** White surface with a fine neutral border and dark text.
- **Hover / Focus:** Darken the primary blue; use a clear 3px keyboard focus outline.

### Navigation
- **Desktop:** A true left sidebar with compact links and a blue, white-text active state.
- **Mobile:** Keep the same section labels in a single horizontal strip; hide decorative icons rather than shrinking labels.
- **Scrolling:** The title bar, section navigation, and content toolbar remain sticky without trapping page scroll.

### Feature Rows
- **Style:** Use a single icon, short heading, compact description, and quiet divider. The three rows explain snapping, saved workspaces, and recall.
- **Responsive behavior:** Hide nonessential tags on narrow screens while preserving the feature copy.

### Build Instructions
- **Style:** Present the real `git clone`, `cd`, and `make dmg` commands in a bordered, white terminal-like panel. Use monospace only for commands and output.
- **Supporting information:** Keep the install follow-up and Accessibility permission requirement adjacent to the instructions.

### Developer Credit
- **Style:** A small muted line beneath the build section, with the developer name linked to `https://suriyaprakhash.com`. Do not give it the visual weight of a primary section.

## Do's and Don'ts

### Do:
- **Do** use the real Slotnr screenshot as the primary product proof.
- **Do** keep “Build from source” the clearest action.
- **Do** explain Accessibility permission before visitors install.
- **Do** keep the project website and developer's personal website distinct.

### Don't:
- **Don't** imply a downloadable release exists unless one is published.
- **Don't** invent testimonials, usage metrics, or developer biography.
- **Don't** promote the developer attribution above the product and build path.
- **Don't** replace the app-window composition with a generic grid of marketing cards.
