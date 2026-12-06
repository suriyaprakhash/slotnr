#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUILD_DIR="${PROJECT_DIR}/build"
APP_DIR="${BUILD_DIR}/Slotnr.app"
CLANG_CACHE="/tmp/clang-cache"

mkdir -p "${BUILD_DIR}" "${CLANG_CACHE}"

# Generate icons if missing
if [ ! -f "${PROJECT_DIR}/Resources/AppIcon.icns" ]; then
    echo "📦 Icons missing, generating AppIcon.icns..."
    bash "${SCRIPT_DIR}/generate_icons.sh"
fi

echo "🚀 Compiling Slotnr native binary..."

SWIFT_SOURCES=(
    "${PROJECT_DIR}/Sources/Slotnr/Models/SnapZone.swift"
    "${PROJECT_DIR}/Sources/Slotnr/Models/SavedLayout.swift"
    "${PROJECT_DIR}/Sources/Slotnr/Models/WindowHistory.swift"
    "${PROJECT_DIR}/Sources/Slotnr/Models/AppSettings.swift"
    "${PROJECT_DIR}/Sources/Slotnr/Managers/AccessibilityManager.swift"
    "${PROJECT_DIR}/Sources/Slotnr/Managers/WindowManager.swift"
    "${PROJECT_DIR}/Sources/Slotnr/Managers/SlotManager.swift"
    "${PROJECT_DIR}/Sources/Slotnr/Managers/DesktopManager.swift"
    "${PROJECT_DIR}/Sources/Slotnr/Managers/HotkeyManager.swift"
    "${PROJECT_DIR}/Sources/Slotnr/UI/DesignComponents.swift"
    "${PROJECT_DIR}/Sources/Slotnr/UI/HUDOverlay.swift"
    "${PROJECT_DIR}/Sources/Slotnr/UI/SnapGridButtons.swift"
    "${PROJECT_DIR}/Sources/Slotnr/UI/SlotCardView.swift"
    "${PROJECT_DIR}/Sources/Slotnr/UI/MenuBarView.swift"
    "${PROJECT_DIR}/Sources/Slotnr/UI/DesktopCardView.swift"
    "${PROJECT_DIR}/Sources/Slotnr/UI/AboutSlotnrView.swift"
    "${PROJECT_DIR}/Sources/Slotnr/UI/MainDashboardView.swift"
    "${PROJECT_DIR}/Sources/Slotnr/AppDelegate.swift"
    "${PROJECT_DIR}/Sources/Slotnr/main.swift"
)

swiftc \
    -O \
    -module-cache-path "${CLANG_CACHE}" \
    -framework Cocoa \
    -framework SwiftUI \
    -framework Carbon \
    -framework ServiceManagement \
    -target arm64-apple-macos13.0 \
    "${SWIFT_SOURCES[@]}" \
    -o "${BUILD_DIR}/Slotnr_bin"

echo "📂 Assembling Slotnr.app bundle..."
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS"
mkdir -p "${APP_DIR}/Contents/Resources"

mv "${BUILD_DIR}/Slotnr_bin" "${APP_DIR}/Contents/MacOS/Slotnr"
chmod +x "${APP_DIR}/Contents/MacOS/Slotnr"

cp "${PROJECT_DIR}/Resources/Info.plist" "${APP_DIR}/Contents/Info.plist"
cp "${PROJECT_DIR}/Resources/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
echo -n "APPLslot" > "${APP_DIR}/Contents/PkgInfo"

xattr -cr "${APP_DIR}" 2>/dev/null || true

# 'make notarize' sets SIGNING_IDENTITY to a Developer ID certificate so the app
# is eligible for notarization. Everything else keeps the fast ad-hoc signature
# used for local development.
if [ -n "${SIGNING_IDENTITY:-}" ]; then
    echo "🔏 Signing application bundle with: ${SIGNING_IDENTITY} (hardened runtime)..."
    codesign \
        -s "${SIGNING_IDENTITY}" \
        --timestamp \
        --force \
        --deep \
        --options runtime \
        --entitlements "${PROJECT_DIR}/Resources/Slotnr.entitlements" \
        "${APP_DIR}"
else
    echo "🔏 Signing application bundle (ad-hoc with hardened runtime)..."
    codesign \
        -s - \
        --force \
        --deep \
        --options runtime \
        --entitlements "${PROJECT_DIR}/Resources/Slotnr.entitlements" \
        "${APP_DIR}"
fi

codesign --verify --deep --strict "${APP_DIR}"
echo "✅ Slotnr.app successfully built and verified at ${APP_DIR}"
