#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=Scripts/config.sh
source "${SCRIPT_DIR}/config.sh"

BUILD_DIR="${PROJECT_DIR}/build"
DMG_PATH="${BUILD_DIR}/${APP_NAME}.dmg"

# --- Notary credentials -------------------------------------------------------
# Two ways to authenticate with Apple's notary service:
#
#   1) Explicit env vars (nice for CI):
#        NOTARY_APPLE_ID=you@example.com \
#        NOTARY_APP_PASSWORD=xxxx xxxx xxxx xxxx \
#        NOTARY_TEAM_ID=XXXXXXXXXX
#
#   2) A stored keychain profile (recommended for local use). Create it once:
#        xcrun notarytool store-credentials "notarize" \
#            --apple-id you@example.com \
#            --team-id XXXXXXXXXX \
#            --password @keychain:my-profile
#
# NOTARY_TEAM_ID and the keychain profile name (NOTARY_KEYCHAIN_PROFILE) have
# defaults in Scripts/config.sh; environment variables override them.
APPLE_ID="${NOTARY_APPLE_ID:-}"
APPLE_PASSWORD="${NOTARY_APP_PASSWORD:-}"
TEAM_ID="${NOTARY_TEAM_ID}"
KEYCHAIN_PROFILE="${NOTARY_KEYCHAIN_PROFILE}"

if [ -n "${APPLE_ID}" ] && [ -n "${APPLE_PASSWORD}" ] && [ -n "${TEAM_ID}" ]; then
    CREDENTIAL_ARGS=(--apple-id "${APPLE_ID}" --password "${APPLE_PASSWORD}" --team-id "${TEAM_ID}")
    CREDENTIAL_LABEL="env credentials (${APPLE_ID} / team ${TEAM_ID})"
else
    CREDENTIAL_ARGS=(--keychain-profile "${KEYCHAIN_PROFILE}")
    CREDENTIAL_LABEL="keychain profile \"${KEYCHAIN_PROFILE}\""
fi

# --- Pre-flight ---------------------------------------------------------------
if [ ! -f "${DMG_PATH}" ]; then
    echo "❌ ${APP_NAME}.dmg not found at ${DMG_PATH}"
    echo "   Run 'make notarize' (it builds + packages first) or 'make dmg' before notarizing."
    exit 1
fi

if [ ! -f "${PROJECT_DIR}/Resources/GoogleService-Info.plist" ]; then
    echo "❌ Resources/GoogleService-Info.plist not found (Firebase configuration)."
    echo "   Download it from the Firebase console (Project settings → Your apps) and"
    echo "   save it there, then rebuild before notarizing."
    exit 1
fi

echo "🔍 Verifying code signature of ${DMG_PATH} ..."
codesign --verify --strict --deep --verbose=2 "${DMG_PATH}"

echo "📤 Submitting to the Apple notary service via ${CREDENTIAL_LABEL}..."
echo "   (Notarization usually takes a few minutes; this waits for a verdict.)"
xcrun notarytool submit "${DMG_PATH}" "${CREDENTIAL_ARGS[@]}" --wait

# --- Staple the resulting ticket ---------------------------------------------
# Prefer the modern 'notarytool staple'; fall back to the legacy 'stapler'
# when running under a Command Line Tools install that lacks the subcommand.
if xcrun notarytool --help 2>/dev/null | grep -qE '^[[:space:]]*staple([[:space:]]|$)'; then
    echo "📎 Stapling notarization ticket (notarytool staple)..."
    xcrun notarytool staple "${DMG_PATH}"
else
    echo "📎 Stapling notarization ticket (stapler staple)..."
    xcrun stapler staple "${DMG_PATH}"
fi

echo "🔎 Validating stapled ticket..."
if xcrun stapler validate "${DMG_PATH}" 2>/dev/null; then
    echo "   ✅ Ticket validation passed."
else
    echo "   ⚠️  Could not validate the stapled ticket locally."
    echo "      The notary verdict above is authoritative; re-run 'xcrun stapler validate ${DMG_PATH}' to confirm."
fi

echo "🎉 ${APP_NAME}.dmg is notarized and stapled at ${DMG_PATH}"
