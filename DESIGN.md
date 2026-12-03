---
name: Slotnr Web
description: A conventional, responsive product website introducing Slotnr window snapping and saved layouts.
colors:
  ink: "#172033"
  muted: "#586579"
  paper: "#fbfcfe"
  white: "#ffffff"
  surface: "#f6f8fb"
  blue: "#007aff"
  blue-deep: "#0069d9"
  blue-soft: "#edf6ff"
  navy: "#111827"
  border: "#e6e9ef"
dark:
  bg: "#0e1013"
  surface: "#161a21"
  surface-soft: "#141821"
  ink: "#edf1f7"
  muted: "#98a4b6"
  border: "#262c36"
  blue-deep: "#38a1ff"
  accent: "#57b1ff"
  navy: "#0a0c10"
typography:
  display:
    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif'
    fontSize: "clamp(39px, 5vw, 62px)"
    fontWeight: 700
    lineHeight: 1.02
    letterSpacing: "-0.055em"
  headline:
    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif'
    fontSize: "clamp(27px, 3.2vw, 38px)"
    fontWeight: 660
    lineHeight: 1.12
    letterSpacing: "-0.045em"
  body:
    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif'
    fontSize: "15-17px"
    lineHeight: 1.65
  label:
    fontFamily: "ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace"
    fontSize: "8-12px"
rounded:
  sm: "8px"
  md: "10px"
  image: "12px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "24px"
  xl: "32px"
components:
  button-primary:
    backgroundColor: "{colors.blue}"
    textColor: "{colors.white}"
    rounded: "{rounded.sm}"
    padding: "0 17px"
    minHeight: "46px"
  button-primary-hover:
    backgroundColor: "{colors.blue-deep}"
  button-secondary:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.sm}"
    padding: "0 17px"
    minHeight: "46px"
---

# Design System: Slotnr Web

## Overview

**Creative North Star: "The Product, Plainly"**

This system applies to the static website in `web/`, not the native SwiftUI app. The site is a conventional product landing page: visitors understand the window-arranging workflow, see the real app, and find truthful source-build steps without learning a simulated desktop interface.

Use the real Slotnr interface as evidence. System typography, cool white and slate surfaces, crisp borders, and a restrained blue accent keep the product legible. Keep the primary build action easy to find and the developer credit quiet.

**Key Characteristics:**
- A simple sticky site header gives direct access to Features; the build action points to the download instructions.
- The hero pairs a concise product promise and source-build actions with the real app screenshot.
- Feature rows explain snapping, saved workspaces, and recall without a card grid.
- Cool neutrals and one clear blue action anchor the palette across breakpoints.

## Colors

The palette pairs cool, readable surfaces with a restrained system-blue accent and a deep navy footer.

### Primary
- **System Blue** (`#007aff`): Source-build actions and active section navigation.
- **Blue Hover** (`#0069d9`): Hover state for the primary action.

### Neutral
- **Ink** (`#172033`): Main headings and high-priority text.
- **Muted Text** (`#586579`): Supporting copy and lower-priority labels.
- **Paper** (`#fbfcfe`): Subtle page and image surfaces.
- **Soft Surface** (`#f6f8fb`): Feature section and developer-credit band.
- **White** (`#ffffff`): Main content and controls.
- **Soft Blue** (`#edf6ff`): Small permission and feature icon surfaces.
- **Navy** (`#111827`): Footer background.
- **Fine Border** (`#e6e9ef`): Dividers and quiet boundaries.

### Dark Mode

The page supports light and dark themes (matching the app's own appearance toggle). A `data-theme` attribute on `<html>` selects the active token set; the visitor's stored choice wins, otherwise the system `prefers-color-scheme` default is applied before first paint. The hero screenshot swaps to the matching app capture (`web/assets/slotnr-light.png` / `web/assets/slotnr-dark.png`).

- **Background** (`#0e1013`): Page background.
- **Surface** (`#161a21`): Panels, controls, and the screenshot frame.
- **Soft Surface** (`#141821`): Feature section band.
- **Dark Ink** (`#edf1f7`): Headings and primary text.
- **Dark Muted** (`#98a4b6`): Supporting copy.
- **Dark Border** (`#262c36` family): Dividers and quiet boundaries.
- **Blue Hover** (`#38a1ff`): Primary-action hover; on dark surfaces the hover lightens instead of darkening.
- **Accent** (`#57b1ff`): Selected tabs and colored feature icons, brightened for dark surfaces.
- **Dark Navy** (`#0a0c10`): Footer background.

System Blue (`#007aff`) is unchanged in both themes; the footer stays deep navy in both.

## Typography

**Display Font:** Apple system sans (`-apple-system`, BlinkMacSystemFont, Segoe UI, sans-serif)
**Body Font:** Apple system sans (`-apple-system`, BlinkMacSystemFont, Segoe UI, sans-serif)
**Label/Mono Font:** `ui-monospace`, SFMono-Regular, Menlo, Monaco, Consolas, monospace

**Character:** Familiar system typography makes the product feel direct and credible. Tight negative tracking gives the hero a confident silhouette; monospace is reserved for build commands and compact technical labels.

### Hierarchy
- **Display** (700, `clamp(39px, 5vw, 62px)`, 1.02 line-height, `-0.055em`): Landing-page headline; reduced on tablet and mobile.
- **Headline** (660, `clamp(27px, 3.2vw, 38px)`, 1.12 line-height, `-0.045em`): Feature and build-section headings.
- **Title** (600-650, 13-17px): Feature names and compact labels.
- **Body** (400, 11–17px, 1.5–1.65 line-height): Explanations and supporting copy.
- **Label** (400–600, 8–12px): Utility metadata and code-adjacent labels.

## Layout

The page uses a centered content width capped at 1180px. The sticky header is a horizontal brand, section navigation, and build action. The hero uses a two-column text-and-image composition; at 820px and below it stacks, with navigation moved onto its own row. At 680px and below, gutters and type scale down, feature rows compact, and build details adapt to the narrow viewport. Feature and developer sections use muted surface bands to separate content without nested cards.

Use generous section padding on desktop and consistent 18px mobile gutters. Keep only the site header sticky. Let feature rows and build instructions use simple separators rather than repeating generic cards.

## Elevation & Depth

Depth is restrained: the product screenshot sits above the page with a soft shadow, and the primary action uses minimal depth. Borders and tonal changes do most of the work.

### Shadow Vocabulary
- **Product screenshot** (`0 22px 48px rgba(38, 68, 105, 0.14), 0 2px 6px rgba(38, 68, 105, 0.07)`): Gives the real dashboard image quiet focus.
- **Primary button** (`0 1px 2px rgba(2, 73, 143, 0.18)`): Minimal action-state depth.

## Shapes

Buttons use 8px corners, the product screenshot uses 12px, and the install panel uses 10px. Favor 1px cool-gray boundaries and keep clipping local to image and content panels.

## Components

### Buttons
- **Shape:** 8px corners with a 46px desktop minimum height and 43px on mobile.
- **Primary:** System Blue with white text; the central action is “Build from source.”
- **Secondary:** White surface with a fine neutral border and dark text.
- **Hover / Focus:** Darken the primary blue; use a clear 3px keyboard focus outline.

### Navigation
- **Desktop:** A conventional horizontal header with the brand at left, a Features link, and a clear build action.
- **Mobile:** The build action stays beside the brand, with the Features link on its own row.
- **Scrolling:** The header remains sticky, with scroll offsets that account for its responsive height.

### Feature Rows
- **Style:** Use a small illustrative icon, short heading, compact description, and quiet divider. The three rows explain snapping, saved workspaces, and recall.
- **Responsive behavior:** Hide nonessential tags on narrow screens while preserving the feature copy.
- **Technology note:** Place a quiet line below the rows: “Slotnr is built with Swift, SwiftUI, AppKit, and macOS Accessibility APIs.”

### Build Instructions
- **Style:** Present the real `git clone`, `cd`, and `make dmg` commands in a bordered, white terminal-like panel. Use monospace only for commands and output.
- **Supporting information:** Keep the install follow-up and Accessibility permission requirement adjacent to the instructions.

### Footer
- **Style:** Place the copyright and “Made by Suriya Prakhash Deenadayalan” attribution only in the footer. Keep “Made by” plain text and underline only the linked name.

## Do's and Don'ts

### Do:
- **Do** use the real Slotnr screenshot as the primary product proof.
- **Do** keep “Build from source” the clearest action.
- **Do** explain Accessibility permission before visitors install.
- **Do** keep the project website and developer's personal website distinct.
- **Do** respect reduced-motion preferences.

### Don't:
- **Don't** imply a downloadable release exists unless one is published.
- **Don't** invent testimonials, usage metrics, or developer biography.
- **Don't** promote the developer attribution above the product and build path.
- **Don't** reintroduce simulated macOS window chrome or a generic grid of marketing cards.
