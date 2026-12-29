#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=Scripts/config.sh
source "${SCRIPT_DIR}/config.sh"

BUILD_DIR="${PROJECT_DIR}/build"
APP_DIR="${BUILD_DIR}/${APP_NAME}.app"
ENTITLEMENTS_PATH="${PROJECT_DIR}/${ENTITLEMENTS_FILE}"
TARGET_TRIPLE="arm64-apple-macosx${MIN_MACOS_VERSION}"

# The Firebase config is optional for local builds; a missing plist just means
# the app runs without analytics. It is required for a release, which is enforced
# by the notarize/publish scripts before signing and uploading.
FIREBASE_PLIST="${PROJECT_DIR}/Resources/GoogleService-Info.plist"
if [ ! -f "${FIREBASE_PLIST}" ]; then
    echo "⚠️  Resources/GoogleService-Info.plist not found; building without Firebase analytics."
    echo "   A release requires it: download from the Firebase console (Project settings →"
    echo "   Your apps) and save it there before running 'make notarize'."
fi

mkdir -p "${BUILD_DIR}"

# Always regenerate the icon so the bundle can never ship a stale AppIcon.icns
# that drifted from Scripts/generate_icons.sh (the previous build-only-when-missing
# behavior left old icons in place after icon updates).
echo "📦 Regenerating AppIcon.icns..."
bash "${SCRIPT_DIR}/generate_icons.sh"

echo "🚀 Compiling ${APP_NAME} with Swift Package Manager..."
swift build \
    --package-path "${PROJECT_DIR}" \
    --configuration release \
    --triple "${TARGET_TRIPLE}"
BIN_DIR="$(swift build \
    --package-path "${PROJECT_DIR}" \
    --configuration release \
    --triple "${TARGET_TRIPLE}" \
    --show-bin-path)"
APP_EXECUTABLE="${BIN_DIR}/Slotnr"
if [ ! -x "${APP_EXECUTABLE}" ]; then
    echo "❌ Compiled executable not found: ${APP_EXECUTABLE}"
    exit 1
fi

echo "📂 Assembling ${APP_NAME}.app bundle..."
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS"
mkdir -p "${APP_DIR}/Contents/Resources"
mkdir -p "${APP_DIR}/Contents/Frameworks"

cp "${APP_EXECUTABLE}" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_DIR}/Contents/MacOS/${APP_NAME}"
SPARKLE_FRAMEWORK="$(find "${PROJECT_DIR}/.build/artifacts" -type d -name Sparkle.framework -print -quit)"
if [ -z "${SPARKLE_FRAMEWORK}" ]; then
    echo "❌ Sparkle.framework not found in Swift Package Manager artifacts."
    exit 1
fi
cp -R "${SPARKLE_FRAMEWORK}" "${APP_DIR}/Contents/Frameworks/"
while IFS= read -r rpath; do
    case "${rpath}" in
        /Library/Developer/*|*/.build/*)
            install_name_tool -delete_rpath "${rpath}" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
            ;;
    esac
done < <(otool -l "${APP_DIR}/Contents/MacOS/${APP_NAME}" | awk '/cmd LC_RPATH/ { getline; getline; print $2 }')
install_name_tool -add_rpath "@executable_path/../Frameworks" "${APP_DIR}/Contents/MacOS/${APP_NAME}"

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
if [ -n "${SPARKLE_PUBLIC_KEY}" ]; then
    /usr/libexec/PlistBuddy -c "Add :SUPublicEDKey string ${SPARKLE_PUBLIC_KEY}" "${PLIST_PATH}"
else
    echo "⚠️  Sparkle update checks are disabled until SPARKLE_PUBLIC_KEY is configured."
fi

cp "${PROJECT_DIR}/Resources/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
if [ -f "${FIREBASE_PLIST}" ]; then
    cp "${FIREBASE_PLIST}" "${APP_DIR}/Contents/Resources/GoogleService-Info.plist"
fi

# Copy localization files
for lproj_dir in "${PROJECT_DIR}"/Resources/*.lproj; do
    if [ -d "${lproj_dir}" ]; then
        lproj_name="$(basename "${lproj_dir}")"
        mkdir -p "${APP_DIR}/Contents/Resources/${lproj_name}"
        cp "${lproj_dir}/Localizable.strings" "${APP_DIR}/Contents/Resources/${lproj_name}/"
    fi
done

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
