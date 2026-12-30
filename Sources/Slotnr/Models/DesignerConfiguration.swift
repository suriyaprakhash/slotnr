import Foundation
import CoreGraphics

struct DesignerResolution: Codable, Equatable, Hashable {
    var width: Int
    var height: Int

    var isValid: Bool {
        (1...65535).contains(width) && (1...65535).contains(height)
    }

    var aspectRatio: Double { Double(width) / Double(height) }
}

struct DesignerZoneColor: Codable, Equatable, Hashable {
    var red: Int
    var green: Int
    var blue: Int

    var isValid: Bool {
        [red, green, blue].allSatisfy { (0...255).contains($0) }
    }

    private static let palette: [DesignerZoneColor] = [
        .init(red: 0, green: 122, blue: 255),
        .init(red: 157, green: 80, blue: 190),
        .init(red: 0, green: 145, blue: 125),
        .init(red: 222, green: 119, blue: 32),
        .init(red: 211, green: 74, blue: 112),
        .init(red: 85, green: 115, blue: 194)
    ]

    static func defaultColor(at index: Int) -> DesignerZoneColor {
        palette[index % palette.count]
    }

    static func nextColor(avoiding zones: [DesignerZone]) -> DesignerZoneColor {
        let used = Set(zones.enumerated().map { $0.element.color ?? defaultColor(at: $0.offset) })
        return palette.first(where: { !used.contains($0) }) ?? defaultColor(at: zones.count)
    }
}

struct DesignerZone: Codable, Equatable, Identifiable {
    var id: UUID
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var color: DesignerZoneColor? = nil

    var isValid: Bool {
        [x, y, width, height].allSatisfy(\.isFinite)
            && x >= 0 && y >= 0 && width > 0 && height > 0
            && x + width <= 1 && y + height <= 1
            && (color?.isValid ?? true)
    }

    func frame(in bounds: CGRect) -> CGRect {
        CGRect(
            x: bounds.minX + bounds.width * x,
            y: bounds.minY + bounds.height * y,
            width: bounds.width * width,
            height: bounds.height * height
        )
    }

    func adjusted(translation: CGSize, canvasSize: CGSize, resizing: Bool) -> DesignerZone {
        guard canvasSize.width.isFinite, canvasSize.height.isFinite,
              canvasSize.width > 0, canvasSize.height > 0,
              translation.width.isFinite, translation.height.isFinite else { return self }
        let dx = Double(translation.width / canvasSize.width)
        let dy = Double(translation.height / canvasSize.height)
        var result = self
        if resizing {
            result.width = min(1 - x, max(min(width, 0.05), width + dx))
            result.height = min(1 - y, max(min(height, 0.05), height + dy))
        } else {
            result.x = min(1 - width, max(0, x + dx))
            result.y = min(1 - height, max(0, y + dy))
        }
        return result
    }

    static func newZone(avoiding zones: [DesignerZone]) -> DesignerZone {
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        let color = DesignerZoneColor.nextColor(avoiding: zones)
        var best: DesignerZone?
        var bestOverlap = Double.infinity
        for size in [0.5, 0.25] {
            let steps = Int(1 / size)
            for row in 0..<steps {
                for column in 0..<steps {
                    let candidate = DesignerZone(id: UUID(), x: Double(column) * size,
                                                 y: Double(row) * size, width: size, height: size, color: color)
                    let frame = candidate.frame(in: unit)
                    let overlap = zones.reduce(0.0) { total, zone in
                        let intersection = frame.intersection(zone.frame(in: unit))
                        return total + (intersection.isNull ? 0 : intersection.width * intersection.height)
                    }
                    if overlap == 0 { return candidate }
                    if overlap < bestOverlap {
                        best = candidate
                        bestOverlap = overlap
                    }
                }
            }
        }
        return best ?? DesignerZone(id: UUID(), x: 0, y: 0, width: 0.5, height: 0.5, color: color)
    }

    func targetFrame(in bounds: CGRect, gap: CGFloat) -> CGRect {
        let raw = frame(in: bounds)
        guard gap > 0 else { return raw }
        let horizontalLimit = max(0, (raw.width - min(raw.width, 1)) / 2)
        let verticalLimit = max(0, (raw.height - min(raw.height, 1)) / 2)
        let left = min(raw.minX <= bounds.minX + 1 ? gap : gap / 2, horizontalLimit)
        let right = min(raw.maxX >= bounds.maxX - 1 ? gap : gap / 2, horizontalLimit)
        let top = min(raw.minY <= bounds.minY + 1 ? gap : gap / 2, verticalLimit)
        let bottom = min(raw.maxY >= bounds.maxY - 1 ? gap : gap / 2, verticalLimit)
        return CGRect(x: raw.minX + left, y: raw.minY + top,
                      width: raw.width - left - right, height: raw.height - top - bottom)
    }

    func previewFrame(in bounds: CGRect, resolution: DesignerResolution, gap: Int) -> CGRect {
        let screen = CGRect(x: 0, y: 0, width: resolution.width, height: resolution.height)
        let target = targetFrame(in: screen, gap: CGFloat(gap))
        return CGRect(x: bounds.minX + target.minX / screen.width * bounds.width,
                      y: bounds.minY + target.minY / screen.height * bounds.height,
                      width: target.width / screen.width * bounds.width,
                      height: target.height / screen.height * bounds.height)
    }

    func targetSize(resolution: DesignerResolution, gap: Int) -> CGSize {
        let screen = CGRect(x: 0, y: 0, width: resolution.width, height: resolution.height)
        return targetFrame(in: screen, gap: CGFloat(gap)).size
    }

    func split(vertical: Bool) -> [DesignerZone]? {
        guard (vertical ? width : height) >= 0.1 else { return nil }
        var first = self
        var second = self
        second.id = UUID()
        second.color = DesignerZoneColor.nextColor(avoiding: [self])
        if vertical {
            first.width = width / 2
            second.x = x + first.width
            second.width = width - first.width
        } else {
            first.height = height / 2
            second.y = y + first.height
            second.height = height - first.height
        }
        guard first.isValid, second.isValid else { return nil }
        return [first, second]
    }
}

enum DesignerGrid: CaseIterable {
    case halves, thirds, centerWide, asymmetric, quarters

    func matches(_ other: [DesignerZone]) -> Bool {
        let own = zones
        return own.count == other.count && zip(own, other).allSatisfy { a, b in
            [a.x - b.x, a.y - b.y, a.width - b.width, a.height - b.height].allSatisfy { abs($0) < 0.001 }
        }
    }

    var zones: [DesignerZone] {
        let rectangles: [(Double, Double, Double, Double)]
        switch self {
        case .halves: rectangles = [(0, 0, 0.5, 1), (0.5, 0, 0.5, 1)]
        case .thirds: rectangles = [(0, 0, 1.0 / 3, 1), (1.0 / 3, 0, 1.0 / 3, 1), (2.0 / 3, 0, 1.0 / 3, 1)]
        case .centerWide: rectangles = [(0, 0, 0.25, 1), (0.25, 0, 0.5, 1), (0.75, 0, 0.25, 1)]
        case .asymmetric: rectangles = [(0, 0, 0.65, 1), (0.65, 0, 0.35, 1)]
        case .quarters: rectangles = [(0, 0, 0.5, 0.5), (0.5, 0, 0.5, 0.5), (0, 0.5, 0.5, 0.5), (0.5, 0.5, 0.5, 0.5)]
        }
        return rectangles.enumerated().map { index, rect in
            DesignerZone(id: UUID(), x: rect.0, y: rect.1, width: rect.2, height: rect.3,
                         color: DesignerZoneColor.defaultColor(at: index))
        }
    }
}

struct DesignerLayout: Codable, Equatable, Identifiable {
    static let gapRange = 0...64
    var id: UUID
    var name: String
    var resolution: DesignerResolution
    var zones: [DesignerZone]
    var gap: Int? = nil

    func effectiveGap(defaultGap: Int) -> Int {
        gap ?? defaultGap
    }
}

struct DesignerConfiguration: Codable, Equatable {
    static let currentVersion = 3
    var version: Int = currentVersion
    var layouts: [DesignerLayout] = []

    enum ValidationError: Error, Equatable {
        case unsupportedVersion(Int)
        case invalidContents
    }

    func validate() throws {
        guard version == Self.currentVersion else {
            throw ValidationError.unsupportedVersion(version)
        }
        guard Set(layouts.map(\.id)).count == layouts.count,
              layouts.allSatisfy({ layout in
                  !layout.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      && layout.resolution.isValid
                      && (layout.gap.map { DesignerLayout.gapRange.contains($0) } ?? true)
                      && Set(layout.zones.map(\.id)).count == layout.zones.count
                      && layout.zones.allSatisfy(\.isValid)
              }) else {
            throw ValidationError.invalidContents
        }

    }
}
