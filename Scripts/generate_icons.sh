#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=Scripts/config.sh
source "${SCRIPT_DIR}/config.sh"

ICONSET_DIR="/tmp/${APP_NAME_SAFE}.iconset"
CLANG_CACHE="/tmp/clang-cache"
MASTER_PNG="/tmp/${APP_NAME_SAFE}_master_1024.png"

mkdir -p "${ICONSET_DIR}" "${CLANG_CACHE}" "${PROJECT_DIR}/Resources"

# When a pre-rendered 1024×1024 master icon is provided (MASTER_ICON_PNG in
# Scripts/config.sh), use it directly; otherwise fall back to the built-in
# renderer below.
case "${MASTER_ICON_PNG}" in
    /*) MASTER_ICON_SOURCE="${MASTER_ICON_PNG}" ;;
    *)  MASTER_ICON_SOURCE="${PROJECT_DIR}/${MASTER_ICON_PNG}" ;;
esac

if [ -f "${MASTER_ICON_SOURCE}" ]; then
    echo "🎨 Using pre-rendered master icon: ${MASTER_ICON_PNG}"
    cp "${MASTER_ICON_SOURCE}" "${MASTER_PNG}"
else
    echo "🎨 Rendering 1024x1024 master icon for ${APP_NAME}..."

    cat << 'EOF' > /tmp/gen_master.swift
import Cocoa
import CoreGraphics

func renderMaster(pixels: Int) -> CGImage? {
    let size = CGFloat(pixels)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: pixels * 4,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else { return nil }
    
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let backgroundRect = rect.insetBy(dx: size * 0.04, dy: size * 0.04)
    let cornerRadius = size * 0.25
    let clipPath = CGPath(roundedRect: backgroundRect,
                          cornerWidth: cornerRadius,
                          cornerHeight: cornerRadius,
                          transform: nil)
    ctx.addPath(clipPath)
    ctx.clip()
    
    // Keep the bundle icon aligned with the in-app logo mark.
    let colors = [
        NSColor(red: 0.118, green: 0.161, blue: 0.231, alpha: 1.0).cgColor,
        NSColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0).cgColor
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(gradient,
                               start: CGPoint(x: size * 0.5, y: size * 0.96),
                               end: CGPoint(x: size * 0.5, y: size * 0.04),
                               options: [])
    }
    
    ctx.addPath(clipPath)
    ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.15).cgColor)
    ctx.setLineWidth(size * 0.028)
    ctx.strokePath()
    
    let padding = size * 0.19
    let spacing = size * 0.07
    let corner = size * 0.06
    let contentSize = size - padding * 2
    let columnSize = (contentSize - spacing) / 2
    let leftRect = CGRect(x: padding, y: padding, width: columnSize, height: contentSize)
    let rightX = leftRect.maxX + spacing
    let upperRect = CGRect(x: rightX, y: padding + columnSize + spacing, width: columnSize, height: columnSize)
    let lowerRect = CGRect(x: rightX, y: padding, width: columnSize, height: columnSize)

    let shapes: [(CGRect, NSColor)] = [
        (leftRect, NSColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 1.0)),
        (upperRect, NSColor(red: 0.008, green: 0.518, blue: 0.780, alpha: 0.9)),
        (lowerRect, NSColor(red: 0.490, green: 0.827, blue: 0.988, alpha: 0.75))
    ]
    for (shapeRect, color) in shapes {
        let path = CGPath(roundedRect: shapeRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        ctx.addPath(path)
        ctx.setFillColor(color.cgColor)
        ctx.fillPath()
    }
    
    return ctx.makeImage()
}

guard let cgImage = renderMaster(pixels: 1024) else {
    print("Failed to render master image")
    exit(1)
}

let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "master.png"
let rep = NSBitmapImageRep(cgImage: cgImage)
if let pngData = rep.representation(using: .png, properties: [:]) {
    try? pngData.write(to: URL(fileURLWithPath: outPath))
    print("Master 1024x1024 image created")
}
EOF

    swiftc -module-cache-path "${CLANG_CACHE}" /tmp/gen_master.swift -o /tmp/gen_master
    /tmp/gen_master "${MASTER_PNG}"
fi

echo "📐 Resizing with sips..."
sips -z 16 16     "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_16x16.png" > /dev/null
sips -z 32 32     "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_16x16@2x.png" > /dev/null
sips -z 32 32     "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_32x32.png" > /dev/null
sips -z 64 64     "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_32x32@2x.png" > /dev/null
sips -z 128 128   "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_128x128.png" > /dev/null
sips -z 256 256   "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_128x128@2x.png" > /dev/null
sips -z 256 256   "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_256x256.png" > /dev/null
sips -z 512 512   "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_256x256@2x.png" > /dev/null
sips -z 512 512   "${MASTER_PNG}" --out "${ICONSET_DIR}/icon_512x512.png" > /dev/null
cp "${MASTER_PNG}" "${ICONSET_DIR}/icon_512x512@2x.png"

# Pack with Apple's native iconutil from the standard .iconset layout
# (icon_16x16.png ... icon_512x512@2x.png, all created above).
echo "🔨 Packing into AppIcon.icns with iconutil..."
rm -f "${PROJECT_DIR}/Resources/AppIcon.icns"
iconutil -c icns "${ICONSET_DIR}" -o "${PROJECT_DIR}/Resources/AppIcon.icns"

rm -rf "${ICONSET_DIR}" "${MASTER_PNG}" /tmp/gen_master.swift /tmp/gen_master
echo "✅ AppIcon.icns successfully generated at ${PROJECT_DIR}/Resources/AppIcon.icns"
