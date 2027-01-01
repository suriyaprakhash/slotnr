import Foundation
import CoreGraphics

enum AutoAlignGrid {
    static func frames(count: Int, in bounds: CGRect, gap: CGFloat) -> [CGRect] {
        guard count > 0, bounds.width > 0, bounds.height > 0 else { return [] }
        let columns = Int(ceil(sqrt(Double(count))))
        let rows = (count + columns - 1) / columns
        let height = bounds.height / CGFloat(rows)
        var frames: [CGRect] = []
        for row in 0..<rows {
            let rowCount = min(columns, count - frames.count)
            let width = bounds.width / CGFloat(rowCount)
            let inset = min(max(0, gap), width / 3, height / 3)
            for column in 0..<rowCount {
                let left = column == 0 ? inset : inset / 2
                let right = column == rowCount - 1 ? inset : inset / 2
                let top = row == 0 ? inset : inset / 2
                let bottom = row == rows - 1 ? inset : inset / 2
                frames.append(CGRect(
                    x: bounds.minX + CGFloat(column) * width + left,
                    y: bounds.minY + CGFloat(row) * height + top,
                    width: width - left - right,
                    height: height - top - bottom
                ))
            }
        }
        return frames
    }
}

struct DragSnapGrid {
    static let spacing: CGFloat = 6
    static let padding: CGFloat = 10

    static func frames(count: Int, in size: CGSize) -> [CGRect] {
        guard count > 0 else { return [] }
        let availableWidth = max(0, size.width - 32)
        let availableHeight = max(0, size.height - 32)
        let maximumColumns = max(1, Int(max(0, availableWidth - 2 * padding + spacing) / 70))
        let rowsAtFiveColumns = (count + 4) / 5
        let needsMoreColumns = CGFloat(rowsAtFiveColumns) * 54 + 2 * padding > availableHeight
        let columns = min(count, min(maximumColumns, needsMoreColumns ? maximumColumns : 5))
        let rows = (count + columns - 1) / columns
        let width = min(availableWidth, CGFloat(columns) * 78 + CGFloat(columns - 1) * spacing + 2 * padding)
        let height = min(availableHeight, CGFloat(rows) * 44 + CGFloat(rows - 1) * spacing + 2 * padding)
        let cellWidth = max(0, (width - 2 * padding - CGFloat(columns - 1) * spacing) / CGFloat(columns))
        let cellHeight = max(0, (height - 2 * padding - CGFloat(rows - 1) * spacing) / CGFloat(rows))
        let origin = CGPoint(x: (size.width - width) / 2, y: (size.height - height) / 2)
        return (0..<count).map { index in
            CGRect(
                x: origin.x + padding + CGFloat(index % columns) * (cellWidth + spacing),
                y: origin.y + padding + CGFloat(index / columns) * (cellHeight + spacing),
                width: cellWidth,
                height: cellHeight
            )
        }
    }

    static func index(at point: CGPoint, count: Int, in size: CGSize) -> Int? {
        frames(count: count, in: size).firstIndex(where: { $0.contains(point) })
    }
}

public enum SnapZone: String, CaseIterable, Identifiable, Codable {
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf
    case maximize
    case topLeftQuarter
    case topRightQuarter
    case bottomLeftQuarter
    case bottomRightQuarter
    case leftThird
    case centerThird
    case rightThird
    case leftTwoThirds
    case rightTwoThirds
    case center
    
    public var id: String { rawValue }
    
    public var title: String {
        switch self {
        case .leftHalf: return localizedTitle("leftHalf", default: "Left Half")
        case .rightHalf: return localizedTitle("rightHalf", default: "Right Half")
        case .topHalf: return localizedTitle("topHalf", default: "Top Half")
        case .bottomHalf: return localizedTitle("bottomHalf", default: "Bottom Half")
        case .maximize: return localizedTitle("fullScreen", default: "Full Screen")
        case .topLeftQuarter: return localizedTitle("topLeft", default: "Top Left")
        case .topRightQuarter: return localizedTitle("topRight", default: "Top Right")
        case .bottomLeftQuarter: return localizedTitle("bottomLeft", default: "Bottom Left")
        case .bottomRightQuarter: return localizedTitle("bottomRight", default: "Bottom Right")
        case .leftThird: return localizedTitle("leftThird", default: "Left 1/3")
        case .centerThird: return localizedTitle("centerThird", default: "Center 1/3")
        case .rightThird: return localizedTitle("rightThird", default: "Right 1/3")
        case .leftTwoThirds: return localizedTitle("leftTwoThirds", default: "Left 2/3")
        case .rightTwoThirds: return localizedTitle("rightTwoThirds", default: "Right 2/3")
        case .center: return localizedTitle("center", default: "Center")
        }
    }

    private func localizedTitle(_ key: String, default fallback: String) -> String {
        LocalizationManager.shared.localizedString("snap.zone.\(key)", default: fallback)
    }

    public var iconName: String {
        switch self {
        case .leftHalf: return "rectangle.lefthalf.filled"
        case .rightHalf: return "rectangle.righthalf.filled"
        case .topHalf: return "rectangle.tophalf.filled"
        case .bottomHalf: return "rectangle.bottomhalf.filled"
        case .maximize: return "arrow.up.left.and.arrow.down.right"
        case .topLeftQuarter: return "rectangle.inset.topleft.filled"
        case .topRightQuarter: return "rectangle.inset.topright.filled"
        case .bottomLeftQuarter: return "rectangle.inset.bottomleft.filled"
        case .bottomRightQuarter: return "rectangle.inset.bottomright.filled"
        case .leftThird: return "rectangle.split.3x1"
        case .centerThird: return "rectangle.split.3x1.fill"
        case .rightThird: return "rectangle.split.3x1"
        case .leftTwoThirds: return "rectangle.split.2x1"
        case .rightTwoThirds: return "rectangle.split.2x1"
        case .center: return "viewfinder"
        }
    }
    
    public var symbolText: String {
        switch self {
        case .leftHalf: return "◧"
        case .rightHalf: return "◨"
        case .topHalf: return "⬒"
        case .bottomHalf: return "⬓"
        case .maximize: return "⛶"
        case .topLeftQuarter: return "◸"
        case .topRightQuarter: return "◹"
        case .bottomLeftQuarter: return "◺"
        case .bottomRightQuarter: return "◿"
        case .leftThird: return "▎"
        case .centerThird: return " ▎ "
        case .rightThird: return "  ▎"
        case .leftTwoThirds: return "▌"
        case .rightTwoThirds: return " ▌"
        case .center: return "▣"
        }
    }
    
    /// Computes the target frame in Accessibility (Quartz) coordinates for a given screen's usable area
    public func targetFrame(for usableRect: CGRect, gap: CGFloat = 0) -> CGRect {
        let x = usableRect.origin.x
        let y = usableRect.origin.y
        let w = usableRect.size.width
        let h = usableRect.size.height
        
        let raw: CGRect
        switch self {
        case .leftHalf:
            raw = CGRect(x: x, y: y, width: w / 2.0, height: h)
        case .rightHalf:
            raw = CGRect(x: x + w / 2.0, y: y, width: w / 2.0, height: h)
        case .topHalf:
            raw = CGRect(x: x, y: y, width: w, height: h / 2.0)
        case .bottomHalf:
            raw = CGRect(x: x, y: y + h / 2.0, width: w, height: h / 2.0)
        case .maximize:
            raw = usableRect
        case .topLeftQuarter:
            raw = CGRect(x: x, y: y, width: w / 2.0, height: h / 2.0)
        case .topRightQuarter:
            raw = CGRect(x: x + w / 2.0, y: y, width: w / 2.0, height: h / 2.0)
        case .bottomLeftQuarter:
            raw = CGRect(x: x, y: y + h / 2.0, width: w / 2.0, height: h / 2.0)
        case .bottomRightQuarter:
            raw = CGRect(x: x + w / 2.0, y: y + h / 2.0, width: w / 2.0, height: h / 2.0)
        case .leftThird:
            raw = CGRect(x: x, y: y, width: w / 3.0, height: h)
        case .centerThird:
            raw = CGRect(x: x + w / 3.0, y: y, width: w / 3.0, height: h)
        case .rightThird:
            raw = CGRect(x: x + 2.0 * (w / 3.0), y: y, width: w / 3.0, height: h)
        case .leftTwoThirds:
            raw = CGRect(x: x, y: y, width: 2.0 * (w / 3.0), height: h)
        case .rightTwoThirds:
            raw = CGRect(x: x + w / 3.0, y: y, width: 2.0 * (w / 3.0), height: h)
        case .center:
            let cw = w * 0.72
            let ch = h * 0.80
            return CGRect(x: x + (w - cw) / 2.0, y: y + (h - ch) / 2.0, width: cw, height: ch)
        }
        
        guard gap > 0 else { return raw }
        let halfGap = gap / 2.0
        let leftInset = (raw.minX <= usableRect.minX + 1) ? gap : halfGap
        let rightInset = (raw.maxX >= usableRect.maxX - 1) ? gap : halfGap
        let topInset = (raw.minY <= usableRect.minY + 1) ? gap : halfGap
        let bottomInset = (raw.maxY >= usableRect.maxY - 1) ? gap : halfGap
        return CGRect(
            x: raw.minX + leftInset,
            y: raw.minY + topInset,
            width: max(80, raw.width - leftInset - rightInset),
            height: max(80, raw.height - topInset - bottomInset)
        )
    }
    
    /// Normalized 0..1 rectangle for miniature layout previews (top-left origin).
    public var normalizedPreviewRect: CGRect {
        switch self {
        case .leftHalf: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .rightHalf: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .topHalf: return CGRect(x: 0, y: 0, width: 1, height: 0.5)
        case .bottomHalf: return CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        case .maximize: return CGRect(x: 0, y: 0, width: 1, height: 1)
        case .topLeftQuarter: return CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .topRightQuarter: return CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .bottomLeftQuarter: return CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRightQuarter: return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .leftThird: return CGRect(x: 0, y: 0, width: 0.333, height: 1)
        case .centerThird: return CGRect(x: 0.333, y: 0, width: 0.333, height: 1)
        case .rightThird: return CGRect(x: 0.666, y: 0, width: 0.334, height: 1)
        case .leftTwoThirds: return CGRect(x: 0, y: 0, width: 0.666, height: 1)
        case .rightTwoThirds: return CGRect(x: 0.334, y: 0, width: 0.666, height: 1)
        case .center: return CGRect(x: 0.14, y: 0.1, width: 0.72, height: 0.8)
        }
    }

    /// Finds the nearest snap zone when a point is inside or within the magnetic
    /// activation distance. Points outside the usable rect do not activate a zone.
    static func nearestZone(
        to point: CGPoint,
        in usableRect: CGRect,
        zones: [SnapZone],
        threshold: CGFloat = 120
    ) -> SnapZone? {
        guard usableRect.contains(point), threshold.isFinite, threshold >= 0 else { return nil }

        let containing = zones.filter { $0.targetFrame(for: usableRect).contains(point) }
        if let best = containing.min(by: {
            let lhs = $0.targetFrame(for: usableRect)
            let rhs = $1.targetFrame(for: usableRect)
            return lhs.width * lhs.height < rhs.width * rhs.height
        }) {
            return best
        }

        var nearest: SnapZone?
        var nearestDistance = CGFloat.greatestFiniteMagnitude
        for zone in zones {
            let frame = zone.targetFrame(for: usableRect)
            let closestX = min(max(point.x, frame.minX), frame.maxX)
            let closestY = min(max(point.y, frame.minY), frame.maxY)
            let distance = hypot(point.x - closestX, point.y - closestY)
            if distance < nearestDistance {
                nearestDistance = distance
                nearest = zone
            }
        }
        return nearestDistance <= threshold ? nearest : nil
    }
}
