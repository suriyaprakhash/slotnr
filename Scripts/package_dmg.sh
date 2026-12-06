#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUILD_DIR="${PROJECT_DIR}/build"
APP_DIR="${BUILD_DIR}/Slotnr.app"
DMG_PATH="${BUILD_DIR}/Slotnr.dmg"
STAGING_DIR="/tmp/Slotnr_DMG_Staging"

# Build app if not present
if [ ! -d "${APP_DIR}" ]; then
    echo "📦 Slotnr.app not found, building..."
    bash "${SCRIPT_DIR}/build_app.sh"
fi

echo "📀 Preparing DMG staging directory..."
rm -rf "${STAGING_DIR}" "${DMG_PATH}"
mkdir -p "${STAGING_DIR}"

# Copy Slotnr.app
cp -R "${APP_DIR}" "${STAGING_DIR}/"
xattr -cr "${STAGING_DIR}/Slotnr.app" 2>/dev/null || true

# Create symlink to /Applications for standard drag-and-drop installer
ln -s /Applications "${STAGING_DIR}/Applications"

# Add Quick Start note
cat << 'EOF' > "${STAGING_DIR}/INSTALLATION.txt"
Slotnr — Window Snapping & Unlimited Workspace Layouts

To install:
1. Drag Slotnr into the Applications folder.
2. Open Slotnr from Applications (or Spotlight).
3. On first launch, grant Accessibility permission when prompted in:
   System Settings > Privacy & Security > Accessibility.
4. Save and recall as many workspace layouts as you need. Keyboard shortcuts are available for the first eight slots.

Global Hotkeys:
- Recall Slots 1..8:  Control + Option + 1..8
- Save to Slots 1..8: Control + Option + Shift + 1..8
- Snap Left Half:     Control + Option + Left Arrow
- Snap Right Half:    Control + Option + Right Arrow
- Maximize:           Control + Option + Up Arrow / Return
- Restore Size:       Control + Option + Down Arrow
EOF

echo "💿 Creating DMG with hdiutil..."
hdiutil create \
    -volname "Slotnr" \
    -srcfolder "${STAGING_DIR}" \
    -ov \
    -format UDZO \
    "${DMG_PATH}"

echo "🔏 Signing DMG..."
DMG_SIGNING_IDENTITY="${SIGNING_IDENTITY:-Developer ID Application: Suriya Prakhash Deenadayalan (UQ92H5QZKS)}"
codesign --sign "${DMG_SIGNING_IDENTITY}" --timestamp --force "${DMG_PATH}"


rm -rf "${STAGING_DIR}"
echo "🎉 DMG successfully created at ${DMG_PATH} ($(du -h "${DMG_PATH}" | cut -f1))"
