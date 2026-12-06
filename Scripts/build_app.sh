#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=Scripts/config.sh
source "${SCRIPT_DIR}/config.sh"

BUILD_DIR="${PROJECT_DIR}/build"
APP_DIR="${BUILD_DIR}/${APP_NAME}.app"
ENTITLEMENTS_PATH="${PROJECT_DIR}/${ENTITLEMENTS_FILE}"
CLANG_CACHE="/tmp/clang-cache"

mkdir -p "${BUILD_DIR}" "${CLANG_CACHE}"

# Always regenerate the icon so the bundle can never ship a stale AppIcon.icns
# that drifted from Scripts/generate_icons.sh (the previous build-only-when-missing
# behavior left old icons in place after icon updates).
echo "📦 Regenerating AppIcon.icns..."
bash "${SCRIPT_DIR}/generate_icons.sh"

echo "🚀 Compiling ${APP_NAME} native binary..."

# Build every Swift source under SOURCES_DIR (sorted for determinism), so the
# script keeps working when sources are added or reorganized.
SWIFT_SOURCES=()
while IFS= read -r -d '' src; do
    SWIFT_SOURCES+=("${src}")
done < <(find "${PROJECT_DIR}/${SOURCES_DIR}" -name '*.swift' -print0 | sort -z)

if [ ${#SWIFT_SOURCES[@]} -eq 0 ]; then
    echo "❌ No Swift sources found in ${SOURCES_DIR}"
    exit 1
fi

swiftc \
    -O \
    -module-cache-path "${CLANG_CACHE}" \
    -framework Cocoa \
    -framework SwiftUI \
    -framework Carbon \
    -framework ServiceManagement \
    -target "arm64-apple-macos${MIN_MACOS_VERSION}" \
    "${SWIFT_SOURCES[@]}" \
    -o "${BUILD_DIR}/${APP_NAME_SAFE}_bin"

echo "📂 Assembling ${APP_NAME}.app bundle..."
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS"
mkdir -p "${APP_DIR}/Contents/Resources"

mv "${BUILD_DIR}/${APP_NAME_SAFE}_bin" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_DIR}/Contents/MacOS/${APP_NAME}"

# Stamp the identity/version values from Scripts/config.sh into the
# Info.plist template.
PLIST_PATH="${APP_DIR}/Contents/Info.plist"
cp "${PROJECT_DIR}/${INFO_PLIST_FILE}" "${PLIST_PATH}"
/usr/libexec/PlistBuddy -c "Set :CFBundleExecutable ${APP_NAME}" "${PLIST_PATH}"
/usr/libexec/PlistBuddy -c "Set :CFBundleName ${APP_NAME}" "${PLIST_PATH}"
/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName ${APP_NAME}" "${PLIST_PATH}"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${APP_BUNDLE_ID}" "${PLIST_PATH}"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${APP_VERSION}" "${PLIST_PATH}"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${APP_BUILD_NUMBER}" "${PLIST_PATH}"
/usr/libexec/PlistBuddy -c "Set :NSHumanReadableCopyright ${APP_COPYRIGHT}" "${PLIST_PATH}"
/usr/libexec/PlistBuddy -c "Set :LSMinimumSystemVersion ${MIN_MACOS_VERSION}" "${PLIST_PATH}"
plutil -replace SlotnrShowsBetaNotice -bool "${SHOW_BETA_NOTICE}" "${PLIST_PATH}"
plutil -replace SlotnrBetaNoticeText -string "${BETA_NOTICE_TEXT}" "${PLIST_PATH}"

cp "${PROJECT_DIR}/Resources/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
echo -n "APPL????" > "${APP_DIR}/Contents/PkgInfo"

xattr -cr "${APP_DIR}" 2>/dev/null || true

# 'make notarize' sets SIGNING_IDENTITY to a Developer ID certificate so the app
# is eligible for notarization. Everything else keeps the fast ad-hoc signature
# used for local development.
if [ ! -f "${ENTITLEMENTS_PATH}" ]; then
    echo "❌ Entitlements file not found: ${ENTITLEMENTS_PATH}"
    echo "   Set ENTITLEMENTS_FILE in Scripts/config.sh (or the environment) to the correct path."
    exit 1
fi

if [ -n "${SIGNING_IDENTITY:-}" ]; then
    echo "🔏 Signing application bundle with: ${SIGNING_IDENTITY} (hardened runtime)..."
    codesign \
        -s "${SIGNING_IDENTITY}" \
        --timestamp \
        --force \
        --deep \
        --options runtime \
        --entitlements "${ENTITLEMENTS_PATH}" \
        "${APP_DIR}"
else
    echo "🔏 Signing application bundle (ad-hoc with hardened runtime)..."
    codesign \
        -s - \
        --force \
        --deep \
        --options runtime \
        --entitlements "${ENTITLEMENTS_PATH}" \
        "${APP_DIR}"
fi

codesign --verify --deep --strict "${APP_DIR}"
echo "✅ ${APP_NAME}.app successfully built and verified at ${APP_DIR}"
