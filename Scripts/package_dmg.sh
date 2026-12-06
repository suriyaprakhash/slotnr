#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=Scripts/config.sh
source "${SCRIPT_DIR}/config.sh"

BUILD_DIR="${PROJECT_DIR}/build"
APP_DIR="${BUILD_DIR}/${APP_NAME}.app"
DMG_PATH="${BUILD_DIR}/${APP_NAME}.dmg"
STAGING_DIR="/tmp/${APP_NAME_SAFE}_DMG_Staging"

# Build app if not present
if [ ! -d "${APP_DIR}" ]; then
    echo "📦 ${APP_NAME}.app not found, building..."
    bash "${SCRIPT_DIR}/build_app.sh"
fi

echo "📀 Preparing DMG staging directory..."
rm -rf "${STAGING_DIR}" "${DMG_PATH}"
mkdir -p "${STAGING_DIR}"

# Copy ${APP_NAME}.app
cp -R "${APP_DIR}" "${STAGING_DIR}/"
xattr -cr "${STAGING_DIR}/${APP_NAME}.app" 2>/dev/null || true

# Create symlink to /Applications for standard drag-and-drop installer
ln -s /Applications "${STAGING_DIR}/Applications"

# Installation note: use Resources/INSTALLATION.txt when the project provides
# one, otherwise fall back to a generic template.
if [ -f "${PROJECT_DIR}/Resources/INSTALLATION.txt" ]; then
    cp "${PROJECT_DIR}/Resources/INSTALLATION.txt" "${STAGING_DIR}/INSTALLATION.txt"
else
    cat > "${STAGING_DIR}/INSTALLATION.txt" <<EOF
${APP_NAME}

To install:
1. Drag ${APP_NAME} into the Applications folder.
2. Open ${APP_NAME} from Applications (or Spotlight).
3. Grant any permissions the app asks for on first launch
   (System Settings > Privacy & Security).
EOF
fi

echo "💿 Creating DMG with hdiutil..."
hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "${STAGING_DIR}" \
    -ov \
    -format UDZO \
    "${DMG_PATH}"

if [ -n "${SIGNING_IDENTITY:-}" ]; then
    echo "🔏 Signing DMG with Developer ID: ${SIGNING_IDENTITY}..."
    codesign --sign "${SIGNING_IDENTITY}" --timestamp --force "${DMG_PATH}"
else
    echo "🔏 Signing DMG ad-hoc for local use..."
    codesign --sign - --force "${DMG_PATH}"
fi


rm -rf "${STAGING_DIR}"
echo "🎉 DMG successfully created at ${DMG_PATH} ($(du -h "${DMG_PATH}" | cut -f1))"
