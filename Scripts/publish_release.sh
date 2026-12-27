#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=Scripts/config.sh
source "${SCRIPT_DIR}/config.sh"

APP_DIR="${PROJECT_DIR}/build/${APP_NAME}.app"
DMG_PATH="${PROJECT_DIR}/build/${APP_NAME}.dmg"
ASSETS_DIR="${PROJECT_DIR}/build/release-assets"
APPCAST_TOOL="${PROJECT_DIR}/.build/artifacts/sparkle/Sparkle/bin/generate_appcast"
PLIST_PATH="${APP_DIR}/Contents/Info.plist"
RELEASE_TAG="v${APP_VERSION}"

if [[ "${APP_VERSION}" == *-* ]]; then
    echo "❌ Sparkle's configured feed follows the latest stable GitHub release; prerelease versions cannot publish updates."
    echo "   Set APP_VERSION to a stable version before running 'make release'."
    exit 1
fi

if [ -z "${SPARKLE_PUBLIC_KEY}" ]; then
    echo "❌ SPARKLE_PUBLIC_KEY is not configured."
    echo "   Run 'make sparkle-keys', then save the printed public key in Scripts/sparkle-public-key."
    exit 1
fi

if [ ! -f "${PROJECT_DIR}/Resources/GoogleService-Info.plist" ]; then
    echo "❌ Resources/GoogleService-Info.plist not found (Firebase configuration)."
    echo "   Download it from the Firebase console (Project settings → Your apps) and"
    echo "   save it there, then run 'make notarize' to rebuild before publishing."
    exit 1
fi

if [ ! -d "${APP_DIR}" ] || [ ! -f "${DMG_PATH}" ]; then
    echo "❌ ${APP_DIR} or ${DMG_PATH} is missing; run 'make notarize' first."
    exit 1
fi

if [ ! -x "${APPCAST_TOOL}" ]; then
    echo "❌ Sparkle release tools are missing; run 'swift package resolve' first."
    exit 1
fi

BUILT_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${PLIST_PATH}")"
BUILT_PUBLIC_KEY="$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "${PLIST_PATH}" 2>/dev/null || true)"
# The build number (CFBundleVersion) is a UTC timestamp stamped at build time,
# so there is no fixed configured value to compare it against; the built bundle
# is the source of truth. Only the marketing version is checked here.
if [ "${BUILT_VERSION}" != "${APP_VERSION}" ]; then
    echo "❌ Built app version ${BUILT_VERSION} does not match configured version ${APP_VERSION}."
    echo "   Run 'make notarize' again after changing the version."
    exit 1
fi
if [ "${BUILT_PUBLIC_KEY}" != "${SPARKLE_PUBLIC_KEY}" ]; then
    echo "❌ Built app does not contain the configured Sparkle public key."
    echo "   Configure SPARKLE_PUBLIC_KEY, then run 'make notarize' again."
    exit 1
fi

echo "🔎 Validating stapled notarization ticket..."
xcrun stapler validate "${DMG_PATH}"

rm -rf "${ASSETS_DIR}"
mkdir -p "${ASSETS_DIR}"
ZIP_PATH="${ASSETS_DIR}/${APP_NAME}.zip"
echo "📦 Archiving ${APP_NAME}.app for Sparkle..."
ditto -c -k --sequesterRsrc --keepParent "${APP_DIR}" "${ZIP_PATH}"

echo "🖋️ Signing update archive and generating appcast..."
"${APPCAST_TOOL}" \
    --download-url-prefix "https://github.com/suriyaprakhash/slotnr/releases/download/${RELEASE_TAG}/" \
    --link "https://slotnr.suriyaprakhash.com/" \
    "${ASSETS_DIR}"

echo "🚀 Publishing GitHub release ${RELEASE_TAG}..."
RELEASE_FILES=("${DMG_PATH}" "${ZIP_PATH}" "${ASSETS_DIR}/appcast.xml")
if [ -n "${NOTES:-}" ]; then
    gh release create "${RELEASE_TAG}" "${RELEASE_FILES[@]}" \
        --title "${APP_NAME} ${APP_VERSION}" \
        --notes "${NOTES}"
else
    gh release create "${RELEASE_TAG}" "${RELEASE_FILES[@]}" \
        --title "${APP_NAME} ${APP_VERSION}" \
        --generate-notes
fi
echo "✅ Published ${RELEASE_TAG} with the DMG, signed Sparkle archive, and appcast."
