# shellcheck shell=bash
# =============================================================================
# Scripts/config.sh — single source of truth for the build tooling.
#
# Every dynamic value used by the Makefile and the Scripts/ tooling (app name,
# bundle ID, version, signing identity, notary team ID, ...) is defined here.
# To reuse this Makefile + Scripts/ folder for a different app, either:
#   * edit the defaults below, or
#   * override any variable from the environment / make command line, e.g.:
#       APP_NAME=OtherApp APP_VERSION=0.1.0 make dmg
#
# The file is meant to be *sourced*, not executed:
#   source Scripts/config.sh
#
# All values flow into the built app:
#   - APP_NAME / APP_BUNDLE_ID / APP_VERSION / APP_BUILD_NUMBER /
#     APP_COPYRIGHT / MIN_MACOS_VERSION are stamped into the bundle's
#     Info.plist at build time (Resources/Info.plist is a template).
#   - APP_NAME drives the .app, .dmg, binary, and /tmp path names.
# =============================================================================

# --- App identity -------------------------------------------------------------

# Human-readable app name. Used for the bundle/executable/DMG names, the
# GitHub release title, and the DMG volume name.
APP_NAME="${APP_NAME:-Slotnr}"

# Reverse-DNS bundle identifier (CFBundleIdentifier).
APP_BUNDLE_ID="${APP_BUNDLE_ID:-com.suriyaprakhash.slotnr}"

# Marketing version (CFBundleShortVersionString). The Makefile's GitHub release
# tag is derived from APP_VERSION.
APP_VERSION="${APP_VERSION:-1.2.0-rc.1}"

# Build number (CFBundleVersion). Defaults to the UTC timestamp of the current
# build in YYYY.MMDD.HHMMSS form, which is always newer than any previous build,
# so it never needs a manual bump. Set APP_BUILD_NUMBER in the environment to
# pin a specific value.
APP_BUILD_NUMBER="${APP_BUILD_NUMBER:-$(date -u +%Y.%m%d.%H%M%S)}"

# Public Sparkle EdDSA key. The matching private key must remain in the
# developer's login keychain and is used by generate_appcast at release time.
# Keep the public key in the ignored local file, or set SPARKLE_PUBLIC_KEY in
# the environment to override it.
SPARKLE_PUBLIC_KEY="${SPARKLE_PUBLIC_KEY:-}"
SPARKLE_PUBLIC_KEY_FILE="${SPARKLE_PUBLIC_KEY_FILE:-${BASH_SOURCE[0]%/*}/sparkle-public-key}"
if [[ -z "${SPARKLE_PUBLIC_KEY}" && -f "${SPARKLE_PUBLIC_KEY_FILE}" ]]; then
    SPARKLE_PUBLIC_KEY="$(< "${SPARKLE_PUBLIC_KEY_FILE}")"
fi

# Optional workspace badge for pre-release builds. 1.1.0 is the first stable
# release, so the beta notice is off by default. Override BETA_NOTICE_TEXT to
# change its hover help if a prerelease build is ever cut from this branch.
SHOW_BETA_NOTICE="${SHOW_BETA_NOTICE:-false}"
BETA_NOTICE_TEXT="${BETA_NOTICE_TEXT:-This is not the final version.}"

# NSHumanReadableCopyright value written into Info.plist.
APP_COPYRIGHT="${APP_COPYRIGHT:-Copyright © 2026 Suriya Prakhash Deenadayalan. Licensed under the GNU General Public License v3.0.}"

# Minimum macOS deployment target (e.g. 13.0). Used for the swiftc
# -target triple and the Info.plist LSMinimumSystemVersion key.
MIN_MACOS_VERSION="${MIN_MACOS_VERSION:-13.0}"

# --- Project layout (paths relative to the repository root) --------------------

# Entitlements file used for codesign.
ENTITLEMENTS_FILE="${ENTITLEMENTS_FILE:-Resources/App.entitlements}"

# Info.plist template; dynamic keys are overwritten from this file at build
# time, so the committed values only matter if you use the plist directly.
INFO_PLIST_FILE="${INFO_PLIST_FILE:-Resources/Info.plist}"

# --- Signing & notarization -----------------------------------------------------

# Developer ID Application identity used for release (notarizable) builds.
# `make notarize` passes this into the scripts as SIGNING_IDENTITY. Plain
# `make build` / `make dmg` sign ad-hoc (fast local development) unless
# SIGNING_IDENTITY is already set in the environment.
SIGNING_IDENTITY_DEFAULT="${SIGNING_IDENTITY_DEFAULT:-Developer ID Application: Suriya Prakhash Deenadayalan (UQ92H5QZKS)}"

# Apple Developer team ID used by the notary service (env NOTARY_TEAM_ID wins).
NOTARY_TEAM_ID="${NOTARY_TEAM_ID:-UQ92H5QZKS}"

# xcrun notarytool keychain profile name (see `notarytool store-credentials`).
NOTARY_KEYCHAIN_PROFILE="${NOTARY_KEYCHAIN_PROFILE:-notarize}"

# --- Icons ----------------------------------------------------------------------

# Optional pre-rendered 1024×1024 master icon (path relative to the repo root
# or absolute). When the file exists, generate_icons.sh uses it directly
# instead of the built-in renderer.
MASTER_ICON_PNG="${MASTER_ICON_PNG:-Resources/AppIcon-1024.png}"

# --- Derived (do not override) ----------------------------------------------------

# APP_NAME with any characters that are awkward in /tmp paths replaced, so
# names containing spaces work for intermediate files.
APP_NAME_SAFE="${APP_NAME//[^a-zA-Z0-9]/_}"
