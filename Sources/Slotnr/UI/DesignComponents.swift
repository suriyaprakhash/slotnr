import SwiftUI
import AppKit

// MARK: - Palette & Tokens

public extension Color {
    static let slotnrBlue = Color(red: 0.0, green: 0.478, blue: 1.0) // #007aff
    static let slotnrSky = Color(red: 0.220, green: 0.741, blue: 0.973) // #38bdf8
    static let slotnrSkyDeep = Color(red: 0.008, green: 0.518, blue: 0.780) // #0284c7
    static let slotnrSkyLight = Color(red: 0.490, green: 0.827, blue: 0.988) // #7dd3fc
    
    static func slotnrMainBg(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.110, green: 0.110, blue: 0.125) // #1c1c20
            : Color(red: 0.984, green: 0.984, blue: 0.992) // #fbfbfd
    }
    
    static func slotnrCardBg(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.153, green: 0.153, blue: 0.173) // #27272c
            : Color.white
    }
    
    static func slotnrSubtleSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.06)
            : Color.black.opacity(0.045)
    }
    
    static func slotnrBorder(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.08)
    }
}

// MARK: - System Appearance Change Watcher

/// Publishes a revision each time the system appearance changes.
///
/// On macOS, a window that is not key never re-evaluates its SwiftUI tree
/// when the system appearance changes, so its colors stay stale until the
/// window becomes key again. Views observe this watcher and rebuild their
/// tree on every change, which keeps light/dark colors in sync immediately.
public final class SystemAppearanceWatcher: NSObject, ObservableObject {
    public static let shared = SystemAppearanceWatcher()

    @Published public private(set) var appearanceChangeCount: Int = 0

    /// Called by the appearance-tracking view (see below) whenever AppKit
    /// reports an effective-appearance change. KVO on the
    /// `AppleInterfaceStyle` default does not work here: changes to
    /// global-domain keys produce no per-key notifications.
    fileprivate func recordAppearanceChange() {
        DispatchQueue.main.async { [weak self] in
            self?.appearanceChangeCount += 1
        }
    }
}

/// Vibrancy view that reports effective-appearance changes to the watcher.
/// AppKit calls `viewDidChangeEffectiveAppearance` on a window's views
/// whenever the system appearance changes, including while the window is
/// not key — exactly the case SwiftUI misses, which leaves stale colors.
public final class AppearanceTrackingVisualEffectView: NSVisualEffectView {
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        SystemAppearanceWatcher.shared.recordAppearanceChange()
    }
}

// MARK: - Native macOS Vibrancy

public struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    let cornerRadius: CGFloat
    let opacity: CGFloat
    
    public init(
        material: NSVisualEffectView.Material = .sidebar,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        cornerRadius: CGFloat = 0,
        opacity: CGFloat = 1
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.cornerRadius = cornerRadius
        self.opacity = opacity
    }
    
    // SwiftUI clip shapes don't clip behind-window blur, so round it with a mask.
    private var maskImage: NSImage? {
        guard cornerRadius > 0 else { return nil }
        let radius = cornerRadius
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
    
    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = AppearanceTrackingVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.maskImage = maskImage
        view.alphaValue = opacity
        return view
    }
    
    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.alphaValue = opacity
    }
}

// MARK: - Slotnr Vector Logo Mark

public struct SlotnrLogoMark: View {
    var size: CGFloat = 36
    
    public init(size: CGFloat = 36) {
        self.size = size
    }
    
    public var body: some View {
        let radius = size * 0.25
        let pad = size * 0.19
        
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.118, green: 0.161, blue: 0.231), // #1e293b
                            Color(red: 0.059, green: 0.090, blue: 0.165)  // #0f172a
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.18), radius: 2, x: 0, y: 1)
            
            HStack(spacing: size * 0.07) {
                RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
                    .fill(Color.slotnrSky)
                
                VStack(spacing: size * 0.07) {
                    RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
                        .fill(Color.slotnrSkyDeep.opacity(0.9))
                    RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
                        .fill(Color.slotnrSkyLight.opacity(0.75))
                }
            }
            .padding(pad)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Sequoia Abstract Wallpaper Background

public struct SequoiaWallpaperView: View {
    @Environment(\.colorScheme) private var colorScheme
    var variant: Int = 0
    
    public init(variant: Int = 0) {
        self.variant = variant
    }
    
    public var body: some View {
        ZStack {
            if colorScheme == .dark {
                LinearGradient(
                    colors: [
                        Color(red: 0.059, green: 0.090, blue: 0.165), // #0f172a
                        Color(red: 0.118, green: 0.106, blue: 0.294), // #1e1b4b
                        Color(red: 0.192, green: 0.063, blue: 0.259)  // #311042
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color(red: 0.118, green: 0.227, blue: 0.541).opacity(0.75), .clear],
                    center: UnitPoint(x: 0.2, y: 0.25),
                    startRadius: 2,
                    endRadius: 90
                )
                RadialGradient(
                    colors: [Color(red: 0.345, green: 0.110, blue: 0.529).opacity(0.65), .clear],
                    center: UnitPoint(x: 0.82, y: 0.22),
                    startRadius: 2,
                    endRadius: 95
                )
                RadialGradient(
                    colors: [Color(red: 0.514, green: 0.094, blue: 0.263).opacity(0.6), .clear],
                    center: UnitPoint(x: 0.62, y: 0.85),
                    startRadius: 2,
                    endRadius: 90
                )
            } else {
                let isWarm = (variant % 3 == 1)
                LinearGradient(
                    colors: isWarm
                        ? [
                            Color(red: 0.98, green: 0.54, blue: 0.42),
                            Color(red: 0.92, green: 0.38, blue: 0.56),
                            Color(red: 0.55, green: 0.45, blue: 0.85)
                        ]
                        : [
                            Color(red: 0.212, green: 0.820, blue: 0.863), // #36d1dc
                            Color(red: 0.357, green: 0.525, blue: 0.898), // #5b86e5
                            Color(red: 0.690, green: 0.416, blue: 0.702)  // #b06ab3
                        ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color(red: 1.0, green: 0.604, blue: 0.463).opacity(0.75), .clear],
                    center: UnitPoint(x: 0.16, y: 0.20),
                    startRadius: 2,
                    endRadius: 80
                )
                RadialGradient(
                    colors: [Color(red: 1.0, green: 0.420, blue: 0.616).opacity(0.65), .clear],
                    center: UnitPoint(x: 0.78, y: 0.85),
                    startRadius: 2,
                    endRadius: 85
                )
            }
        }
    }
}

// MARK: - Miniature Layout Preview

enum PreviewLayerLayout {
    static func drawIndices(windowCount: Int, limit: Int, frontToBack: Bool) -> [Int] {
        let count = min(max(0, limit), windowCount)
        return frontToBack ? Array((0..<count).reversed()) : Array(0..<count)
    }

    static func depths(for frames: [CGRect]) -> [Int] {
        frames.indices.map { index in
            frames[..<index].filter { $0.intersects(frames[index]) }.count
        }
    }
}

public struct MiniLayoutPreview: View {
    let frames: [CGRect]
    let appIcons: [NSImage]
    let desktopSurfaceIcon: NSImage?
    let highlightedWindowIndex: Int?
    let explicitBounds: CGRect?
    let referenceSize: CGSize
    let previewZoneRect: CGRect?
    var variant: Int = 0
    var cornerRadius: CGFloat = 7
    /// When true, the input arrays are in SLS stacking order (index 0 = frontmost).
    /// The preview then draws the backmost window first so the front window
    /// appears on top, matching the real desktop z-axis.
    var frontToBackOrder: Bool = false
    /// Draws every window in the same grey, with no highlighted title bar.
    var grayWindows: Bool = false
    var windowLimit: Int = 8
    var showsLayers: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var localizationManager = LocalizationManager.shared
    
    public init(
        frames: [CGRect],
        appIcons: [NSImage] = [],
        desktopSurfaceIcon: NSImage? = nil,
        highlightedWindowIndex: Int? = nil,
        referenceBounds: CGRect? = nil,
        referenceSize: CGSize? = nil,
        previewZoneRect: CGRect? = nil,
        variant: Int = 0,
        cornerRadius: CGFloat = 7,
        frontToBackOrder: Bool = false,
        grayWindows: Bool = false,
        windowLimit: Int = 8,
        showsLayers: Bool = false
    ) {
        self.grayWindows = grayWindows
        self.windowLimit = windowLimit
        self.showsLayers = showsLayers
        self.frames = frames
        self.appIcons = appIcons
        self.desktopSurfaceIcon = desktopSurfaceIcon
        self.highlightedWindowIndex = highlightedWindowIndex
        self.previewZoneRect = previewZoneRect
        self.frontToBackOrder = frontToBackOrder
        if let referenceBounds, referenceBounds.width > 100, referenceBounds.height > 100 {
            self.explicitBounds = referenceBounds
            self.referenceSize = referenceBounds.size
        } else if let referenceSize, referenceSize.width > 100, referenceSize.height > 100 {
            self.explicitBounds = nil
            self.referenceSize = referenceSize
        } else {
            self.explicitBounds = nil
            let mainSize = NSScreen.screens.first?.frame.size ?? NSScreen.main?.frame.size ?? CGSize(width: 1512, height: 982)
            self.referenceSize = mainSize
        }
        self.variant = variant
        self.cornerRadius = cornerRadius
    }
    
    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let bounds = normalizedBoundingBox()
            
            ZStack(alignment: .topLeading) {
                SequoiaWallpaperView(variant: variant)
                
                // Draw back-to-front so overlapping windows stack like the real desktop.
                let drawIndices = PreviewLayerLayout.drawIndices(
                    windowCount: frames.count, limit: windowLimit, frontToBack: frontToBackOrder
                )
                let depths = showsLayers && frontToBackOrder
                    ? PreviewLayerLayout.depths(for: Array(frames.prefix(drawIndices.count)))
                    : []
                let maxDepth = depths.max() ?? 0
                let layerScale: CGFloat = maxDepth > 0 ? 0.78 : 1
                
                ForEach(drawIndices, id: \.self) { idx in
                    let rect = frames[idx]
                    let rawX = (rect.minX - bounds.minX) / max(1, bounds.width)
                    let rawY = (rect.minY - bounds.minY) / max(1, bounds.height)
                    let normX = max(0, min(0.88, rawX))
                    let normY = max(0, min(0.86, rawY))
                    let normW = max(0.10, min(1.0 - normX, rect.width / max(1, bounds.width)))
                    let normH = max(0.12, min(1.0 - normY, rect.height / max(1, bounds.height)))
                    
                    let pad: CGFloat = 3
                    let innerW = max(4, w - pad * 2)
                    let innerH = max(4, h - pad * 2)
                    let winW = max(8, normW * innerW - 2)
                    let winH = max(7, normH * innerH - 2)
                    let isHighlighted = idx == highlightedWindowIndex
                    let layerDepth = depths.isEmpty ? 0 : depths[idx]
                    let layerFraction = maxDepth > 0 ? CGFloat(layerDepth) / CGFloat(maxDepth) : 0
                    // Icons scale with their window rect; the cap grows with the preview size
                    let iconCap = min(40, max(20, min(w, h) * 0.20))
                    let iconSize = min(iconCap, max(7, min(winW, winH) * 0.72))
                    let iconRadius = min(6, max(1.5, iconSize * 0.22))
                    
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(
                            grayWindows
                            ? Color(white: colorScheme == .dark ? 0.72 : 0.86)
                            : idx == 0
                            ? (colorScheme == .dark ? Color.white.opacity(0.92) : Color.white.opacity(0.95))
                            : (colorScheme == .dark ? Color.white.opacity(0.74) : Color.white.opacity(0.84))
                        )
                        .overlay(
                            VStack(spacing: 0) {
                                Rectangle()
                                    .fill(!grayWindows && (isHighlighted || (highlightedWindowIndex == nil && idx == 0)) ? Color.slotnrBlue.opacity(0.90) : Color.black.opacity(grayWindows ? 0.28 : 0.16))
                                    .frame(height: max(2, min(4, winH * 0.22)))
                                Spacer(minLength: 0)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 2.5, style: .continuous))
                        )
                        .overlay(alignment: maxDepth > 0 ? .bottomTrailing : .center) {
                            if idx < appIcons.count {
                                Image(nsImage: appIcons[idx])
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(
                                        width: maxDepth > 0 ? min(iconSize, 18) : iconSize,
                                        height: maxDepth > 0 ? min(iconSize, 18) : iconSize
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: iconRadius, style: .continuous))
                                    .padding(maxDepth > 0 ? 2 : 0)
                            }
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .stroke(Color.slotnrBlue, lineWidth: isHighlighted ? 2 : 0)
                        )
                        .shadow(
                            color: isHighlighted ? Color.slotnrBlue.opacity(0.55) : Color.black.opacity(0.18),
                            radius: isHighlighted ? 4 : 1.5,
                            x: 0,
                            y: 1
                        )
                        .frame(width: winW, height: winH)
                        .scaleEffect(layerScale, anchor: .topLeading)
                        .rotation3DEffect(
                            .degrees(maxDepth > 0 ? 10 : 0),
                            axis: (x: 1, y: 0, z: 0),
                            anchor: .topLeading
                        )
                        .offset(
                            x: pad + (normX * innerW + 1) * layerScale + layerFraction * innerW * 0.18,
                            y: pad + (normY * innerH + 1) * layerScale + layerFraction * innerH * 0.18
                        )
                }

            }
            .blur(radius: previewZoneRect == nil ? 0 : 3)
            .overlay(alignment: .topLeading) {
                if let previewZoneRect {
                    let inset: CGFloat = 3
                    let contentWidth = max(0, w - inset * 2)
                    let contentHeight = max(0, h - inset * 2)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.slotnrBlue.opacity(colorScheme == .dark ? 0.30 : 0.24))
                        .overlay(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .stroke(Color.slotnrBlue, lineWidth: 1.2)
                        )
                        .frame(
                            width: previewZoneRect.width * contentWidth,
                            height: previewZoneRect.height * contentHeight
                        )
                        .offset(
                            x: inset + previewZoneRect.minX * contentWidth,
                            y: inset + previewZoneRect.minY * contentHeight
                        )
                        .allowsHitTesting(false)
                }
            }
        }
        .overlay(alignment: .topLeading) {
            if let desktopSurfaceIcon {
                HStack(spacing: 4) {
                    Image(nsImage: desktopSurfaceIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 12, height: 12)
                        .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                    Text(localizationManager.localizedString("desktop.finder", default: "Finder Desktop"))
                        .font(.system(size: 9, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundColor(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.62), in: Capsule())
                .padding(7)
                .allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Color.black.opacity(colorScheme == .dark ? 0.35 : 0.12), lineWidth: 1)
        )
    }
    
    private func normalizedBoundingBox() -> CGRect {
        if let explicitBounds {
            return explicitBounds
        }
        guard !frames.isEmpty else {
            return CGRect(origin: .zero, size: referenceSize)
        }
        var minX = frames.map(\.minX).min() ?? 0
        var minY = frames.map(\.minY).min() ?? 0
        var maxX = frames.map(\.maxX).max() ?? referenceSize.width
        var maxY = frames.map(\.maxY).max() ?? referenceSize.height
        
        // Anchor within primary screen size if frames are inside it so relative positions stay intuitive
        if minX >= 0, minY >= 0, maxX <= referenceSize.width + 40, maxY <= referenceSize.height + 40 {
            minX = 0
            minY = 0
            maxX = referenceSize.width
            maxY = referenceSize.height
        }
        return CGRect(
            x: minX,
            y: minY,
            width: max(referenceSize.width * 0.5, maxX - minX),
            height: max(referenceSize.height * 0.5, maxY - minY)
        )
    }
}

// MARK: - Geometric Snap Zone Diagram

public struct SnapZoneDiagram: View {
    let zone: SnapZone
    var width: CGFloat = 24
    var height: CGFloat = 16
    var isActive: Bool = false
    
    @Environment(\.colorScheme) private var colorScheme
    
    public init(zone: SnapZone, width: CGFloat = 24, height: CGFloat = 16, isActive: Bool = false) {
        self.zone = zone
        self.width = width
        self.height = height
        self.isActive = isActive
    }
    
    public var body: some View {
        let norm = zone.normalizedPreviewRect
        let inset: CGFloat = 2
        let innerW = max(2, width - inset * 2)
        let innerH = max(2, height - inset * 2)
        
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .stroke(
                            isActive ? Color.slotnrBlue : Color.primary.opacity(0.28),
                            lineWidth: 1.2
                        )
                )
            
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(isActive ? Color.slotnrBlue : Color.primary.opacity(0.72))
                .frame(
                    width: max(3, norm.width * innerW),
                    height: max(3, norm.height * innerH)
                )
                .offset(
                    x: inset + norm.minX * innerW,
                    y: inset + norm.minY * innerH
                )
        }
        .frame(width: width, height: height)
    }
}

// MARK: - macOS Keycap Badge

public struct MacKeycapBadge: View {
    let text: String
    var compact: Bool = false
    
    @Environment(\.colorScheme) private var colorScheme
    
    public init(_ text: String, compact: Bool = false) {
        self.text = text
        self.compact = compact
    }
    
    public var body: some View {
        Text(text)
            .font(.system(size: compact ? 9.5 : 11, weight: .medium, design: .rounded))
            .foregroundColor(colorScheme == .dark ? Color.white.opacity(0.85) : Color.black.opacity(0.75))
            .frame(minWidth: compact ? 16 : 22, minHeight: compact ? 16 : 22)
            .padding(.horizontal, compact ? 4 : 6)
            .background(
                RoundedRectangle(cornerRadius: compact ? 4 : 5.5, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 4 : 5.5, style: .continuous)
                    .stroke(colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.10), lineWidth: 0.75)
            )
    }
}

public struct ShortcutKeySequence: View {
    let keys: [String]
    
    public init(_ keys: [String]) {
        self.keys = keys
    }
    
    public var body: some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { key in
                MacKeycapBadge(key)
            }
        }
    }
}

// MARK: - Shared Scroll Theme (Dashed Rail)

/// Axis along which a scrollable area reports its scroll metrics.
enum ScrollAxis {
    case vertical
    case horizontal
}

/// A one-shot request to move an area's scroll position, either to a
/// fraction of its scroll range or by a fixed number of points. Each
/// request carries a unique id, so repeated seeks to the same position
/// still take effect.
struct ScrollSeekRequest: Equatable {
    enum Destination: Equatable {
        case fraction(CGFloat)
        case step(by: CGFloat)
    }

    let destination: Destination
    let duration: TimeInterval
    let id = UUID()

    static func fraction(_ fraction: CGFloat) -> ScrollSeekRequest {
        ScrollSeekRequest(destination: .fraction(fraction), duration: 0)
    }

    static func step(_ points: CGFloat, duration: TimeInterval) -> ScrollSeekRequest {
        ScrollSeekRequest(destination: .step(by: points), duration: duration)
    }
}

/// Insets a dashed track away from the outer edge of its scroll area, on the
/// side facing away from the content (trailing for vertical tracks, bottom
/// for horizontal ones), so the ticks never touch the window edge.
private struct TrackInsetModifier: ViewModifier {
    let axis: ScrollAxis
    let inset: CGFloat

    func body(content: Content) -> some View {
        switch axis {
        case .vertical:
            content.padding(.trailing, inset)
        case .horizontal:
            content.padding(.bottom, inset)
        }
    }
}

/// The visual style of the scroll indicator.
enum ScrollTrackStyle {
    /// A solid rounded bar, like the macOS overlay scroller.
    case solid
    /// A dashed rail whose dashes fade in around the current scroll position.
    case dashed
}

/// A scroll track drawn on top of the scrollable area, so every scrollable
/// area shares the same scroll theme and geometry regardless of the selected
/// style. The style only changes the indicator's appearance; the track's
/// geometry, position, and gesture are identical across styles, so the cards
/// never shift when the style is switched.
struct ScrollTrackView: View {
    var axis: ScrollAxis = .vertical
    var style: ScrollTrackStyle = .dashed
    let scrollOffset: CGFloat
    let viewport: CGFloat
    let content: CGFloat
    let onSeek: ((CGFloat) -> Void)?

    @Environment(\.colorScheme) private var colorScheme

    private let tickThickness: CGFloat = 1.5
    private let tickLength: CGFloat = 6
    private let tickGap: CGFloat = 4

    /// Matches the system overlay scroller's band: a narrow strip sitting a
    /// few points off the edge, so both styles occupy the exact same spot.
    private let trackThickness: CGFloat = 8

    /// Keeps the strip off the window chrome without letting it creep
    /// toward the cards.
    private let trackInset: CGFloat = 2

    /// Dash pitch, so the tick density stays the same on every screen and
    /// the dashes fill the whole track instead of clustering at a fixed
    /// count.
    private var tickPitch: CGFloat { tickLength + tickGap }

    /// How far the glow reaches along the rail. Dashes fade to the
    /// base tint over this many points, so the lit section widens and
    /// narrows like a gradient as you scroll.
    private var haloRadius: CGFloat { tickPitch * 6.5 }

    /// Opacity bounds of the gradient. Dashes away from the focus sit at the
    /// base tint, where only the last few remain discernible; dashes beside
    /// the focus peak at full strength.
    private var tickBaseOpacity: CGFloat { colorScheme == .dark ? 0.10 : 0.08 }
    private var tickPeakOpacity: CGFloat { colorScheme == .dark ? 0.58 : 0.52 }

    /// The lit band spans three dashes plus the two gaps between them,
    /// matching the dash rhythm of the rail.
    private var bandLength: CGFloat { 3 * tickLength + 2 * tickGap }

    /// The solid style's bar is a touch thinner than the rail band, matching
    /// the macOS overlay scroller's proportions.
    private let solidBarThickness: CGFloat = 6

    private var scrollRange: CGFloat {
        max(0, content - max(0, viewport))
    }

    private var progress: CGFloat {
        guard scrollRange > 1 else { return 0 }
        let signed: CGFloat
        switch axis {
        case .vertical:
            // The vertical reader publishes the offset as a negative value
            // (how far the content has moved below the top edge).
            signed = -scrollOffset
        case .horizontal:
            signed = scrollOffset
        }
        return min(1, max(0, signed / scrollRange))
    }

    var body: some View {
        GeometryReader { geo in
            let length = axis == .vertical ? geo.size.height : geo.size.width

            ZStack {
                switch style {
                case .dashed:
                    dashedRail(in: geo.size, length: length)
                case .solid:
                    solidBar(in: geo.size, length: length)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(.easeInOut(duration: 0.12), value: progress)
            .contentShape(Rectangle())
            .gesture(seekGesture(in: geo.size))
        }
        .frame(
            width: axis == .vertical ? trackThickness : nil,
            height: axis == .horizontal ? trackThickness : nil
        )
        .modifier(TrackInsetModifier(axis: axis, inset: trackInset))
    }

    // MARK: - Dashed style

    /// The dashed rail: ticks that fade in around the current scroll position,
    /// brightest at the focus and dimming toward the edges.
    private func dashedRail(in size: CGSize, length: CGFloat) -> some View {
        let count = max(2, Int(length / tickPitch) + 1)
        return ZStack {
            ForEach(0..<count, id: \.self) { tick in
                tickShape(tickIndex: tick, of: count, in: size)
                    .position(position(for: tick, of: count, in: size))
            }
        }
    }

    private func tickShape(tickIndex: Int, of count: Int, in size: CGSize) -> some View {
        let fraction = count > 1 ? CGFloat(tickIndex) / CGFloat(count - 1) : 0
        let tickCenter: CGFloat
        switch axis {
        case .vertical:
            tickCenter = tickThickness / 2 + fraction * max(0, size.height - tickThickness)
        case .horizontal:
            tickCenter = tickThickness / 2 + fraction * max(0, size.width - tickThickness)
        }
        let travel = max(0, (axis == .vertical ? size.height : size.width) - bandLength)
        let bandCenter = bandLength / 2 + min(max(progress, 0), 1) * travel
        let distance = abs(tickCenter - bandCenter)
        // Smooth falloff: full strength beside the focus, fading to the base
        // tint over the halo radius, so the dashes appear gradually as you
        // scroll like a travelling gradient.
        let blend = max(0, 1 - distance / haloRadius)
        let eased = blend * blend * (3 - 2 * blend)
        let opacity = tickBaseOpacity + (tickPeakOpacity - tickBaseOpacity) * eased

        return Capsule()
            .fill(Color.secondary.opacity(opacity))
            .frame(
                width: axis == .vertical ? tickLength : tickThickness,
                height: axis == .vertical ? tickThickness : tickLength
            )
    }

    // MARK: - Solid style

    /// The solid style: a single rounded bar whose length mirrors the visible
    /// fraction, exactly like the macOS overlay scroller.
    private func solidBar(in size: CGSize, length: CGFloat) -> some View {
        let visibleFraction = content > 0 ? min(1, max(0, viewport / content)) : 1
        let barLength = max(tickPitch * 3, visibleFraction * length)
        let travel = max(0, length - barLength)
        let start = min(max(progress, 0), 1) * travel

        return Capsule()
            .fill(Color.primary.opacity(colorScheme == .dark ? 0.5 : 0.4))
            .frame(
                width: axis == .vertical ? solidBarThickness : barLength,
                height: axis == .vertical ? barLength : solidBarThickness
            )
            .position(
                x: axis == .horizontal ? barLength / 2 + start : size.width / 2,
                y: axis == .vertical ? barLength / 2 + start : size.height / 2
            )
    }

    private func position(for tick: Int, of count: Int, in size: CGSize) -> CGPoint {
        let fraction = count > 1 ? CGFloat(tick) / CGFloat(count - 1) : 0
        switch axis {
        case .vertical:
            return CGPoint(
                x: size.width / 2,
                y: tickThickness / 2 + fraction * max(0, size.height - tickThickness)
            )
        case .horizontal:
            return CGPoint(
                x: tickThickness / 2 + fraction * max(0, size.width - tickThickness),
                y: size.height / 2
            )
        }
    }

    private func seekGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                let fraction: CGFloat
                switch axis {
                case .vertical:
                    fraction = value.location.y / max(1, size.height)
                case .horizontal:
                    fraction = value.location.x / max(1, size.width)
                }
                onSeek?(min(max(fraction, 0), 1))
            }
    }
}

/// Publishes the enclosing scroll view's offset for the given axis while
/// hiding its native scrollers, leaving the dashed rail as the only scroll
/// indicator. Content and viewport sizes are measured separately through the
/// scroll content geometry so the rail never stays hidden after appearing.
struct ScrollPositionReader: NSViewRepresentable {
    var axis: ScrollAxis = .vertical
    /// When true, the reader hides the enclosing scroll views' native
    /// indicators, leaving the dashed rail as the only scroll indicator.
    /// When false, the native scrollers stay visible.
    var hidesNativeScrollers: Bool = true
    @Binding var scrollOffset: CGFloat
    var seekRequest: ScrollSeekRequest?

    func makeCoordinator() -> Coordinator {
        Coordinator(scrollOffset: $scrollOffset)
    }

    func makeNSView(context: Context) -> NSView {
        let view = ScrollPositionMarker()
        view.axis = axis
        view.hidesNativeScrollers = hidesNativeScrollers
        view.onScroll = context.coordinator.update
        view.applyScrollTheme()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.updateBindings(scrollOffset: $scrollOffset)
        guard let view = nsView as? ScrollPositionMarker else { return }
        view.axis = axis
        view.hidesNativeScrollers = hidesNativeScrollers
        view.onScroll = context.coordinator.update
        if let seekRequest {
            view.applyIfRequested(seekRequest)
        }
        view.applyScrollTheme()
    }

    final class Coordinator {
        private var scrollOffset: Binding<CGFloat>

        init(scrollOffset: Binding<CGFloat>) {
            self.scrollOffset = scrollOffset
        }

        func updateBindings(scrollOffset: Binding<CGFloat>) {
            self.scrollOffset = scrollOffset
        }

        func update(scrollOffset: CGFloat) {
            self.scrollOffset.wrappedValue = scrollOffset
        }
    }
}

private final class ScrollPositionMarker: NSView {
    var axis: ScrollAxis = .vertical
    var hidesNativeScrollers = true
    var onScroll: ((CGFloat) -> Void)?
    private var observedClipViewIDs = Set<ObjectIdentifier>()
    private var boundsObserver: NSObjectProtocol?
    private var additionalBoundsObservers: [NSObjectProtocol] = []
    private var lastSeekID: UUID?
    private var animationTimer: Timer?
    private var animationStart: CFTimeInterval = 0
    private var animationFrom: CGFloat = 0
    private var animationTo: CGFloat = 0
    private var animationDuration: TimeInterval = 0

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        applyScrollTheme()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyScrollTheme()
    }

    deinit {
        animationTimer?.invalidate()
        ([boundsObserver].compactMap { $0 } + additionalBoundsObservers)
            .forEach(NotificationCenter.default.removeObserver)
    }

    /// Hides the native scrollers of the enclosing scroll views and keeps the
    /// published metrics fresh, including before the first scroll event so a
    /// rail never stays hidden after appearing.
    func applyScrollTheme() {
        refresh()
        DispatchQueue.main.async { [weak self] in
            self?.refresh()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.refresh()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.refresh()
        }
    }

    /// Moves the enclosing scroll view for the request, either instantly or
    /// with a gliding ease-out animation, but only when the request is new.
    /// Returns whether the request was applied.
    @discardableResult
    func applyIfRequested(_ request: ScrollSeekRequest) -> Bool {
        guard request.id != lastSeekID else { return false }
        lastSeekID = request.id
        animationTimer?.invalidate()
        animationTimer = nil

        let target: CGFloat
        switch request.destination {
        case .fraction(let fraction):
            target = scrollRange() * min(max(fraction, 0), 1)
        case .step(let delta):
            target = currentOffset() + delta
        }

        guard request.duration > 0 else {
            setClipOffset(target)
            publishMetrics()
            return true
        }

        animationFrom = currentOffset()
        animationTo = max(0, min(target, scrollRange()))
        animationStart = CACurrentMediaTime()
        animationDuration = request.duration
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.advanceAnimation()
        }
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
        return true
    }

    /// Advances a running glide animation with an ease-out curve, so the
    /// movement starts fast and settles slowly, like a native scroller.
    private func advanceAnimation() {
        let elapsed = CACurrentMediaTime() - animationStart
        guard animationDuration > 0 else { return }
        let progress = min(1, elapsed / animationDuration)
        let eased = 1 - pow(1 - Double(progress), 3)
        let value = animationFrom + (animationTo - animationFrom) * CGFloat(eased)
        setClipOffset(value)
        publishMetrics()
        if progress >= 1 {
            animationTimer?.invalidate()
            animationTimer = nil
        }
    }

    private func currentOffset() -> CGFloat {
        guard let scrollView = ancestorScrollView,
              let documentView = scrollView.documentView else { return 0 }
        switch axis {
        case .vertical:
            let contentHeight = documentView.bounds.height
            let visibleRect = documentView.visibleRect
            return documentView.isFlipped
                ? max(0, visibleRect.minY)
                : max(0, contentHeight - visibleRect.maxY)
        case .horizontal:
            return max(0, documentView.visibleRect.minX)
        }
    }

    /// Moves the enclosing scroll view's clip to the given offset (points
    /// from the leading edge), accounting for a flipped document view.
    private func setClipOffset(_ offset: CGFloat) {
        guard let scrollView = ancestorScrollView,
              let documentView = scrollView.documentView else { return }
        let clipView = scrollView.contentView
        switch axis {
        case .vertical:
            let contentHeight = documentView.bounds.height
            let visibleHeight = clipView.bounds.height
            let range = max(0, contentHeight - visibleHeight)
            let clamped = max(0, min(offset, range))
            let originY = documentView.isFlipped ? clamped : range - clamped
            clipView.setBoundsOrigin(NSPoint(x: 0, y: originY))
        case .horizontal:
            let contentWidth = documentView.bounds.width
            let visibleWidth = clipView.bounds.width
            let range = max(0, contentWidth - visibleWidth)
            let clamped = max(0, min(offset, range))
            clipView.setBoundsOrigin(NSPoint(x: clamped, y: 0))
        }
    }

    private func scrollRange() -> CGFloat {
        guard let scrollView = ancestorScrollView,
              let documentView = scrollView.documentView else { return 0 }
        switch axis {
        case .vertical:
            return max(0, documentView.bounds.height - scrollView.contentView.bounds.height)
        case .horizontal:
            return max(0, documentView.bounds.width - scrollView.contentView.bounds.width)
        }
    }

    private var ancestorScrollView: NSScrollView? {
        var ancestor = superview
        while let view = ancestor {
            if let scrollView = view as? NSScrollView {
                return scrollView
            }
            ancestor = view.superview
        }
        return nil
    }

    private func refresh() {
        applyNativeScrollerVisibility()
        publishMetrics()
    }

    /// Shows or hides the enclosing scroll views' native indicators, so the
    /// dashed rail and the native scrollers never appear at the same time.
    /// In native mode an indicator exists only on the axes that actually
    /// overflow, and the scroller keeps its standard system appearance: a
    /// thin overlay bar that fades in while scrolling and hides afterwards,
    /// exactly like System Settings and other native apps.
    private func applyNativeScrollerVisibility() {
        let scrollViews = containingScrollViews()
        for scrollView in scrollViews {
            let hidden = hidesNativeScrollers
            let verticalOverflow: Bool
            let horizontalOverflow: Bool
            if let documentView = scrollView.documentView {
                verticalOverflow = documentView.bounds.height > scrollView.contentView.bounds.height + 1
                horizontalOverflow = documentView.bounds.width > scrollView.contentView.bounds.width + 1
            } else {
                verticalOverflow = false
                horizontalOverflow = false
            }
            scrollView.hasVerticalScroller = !hidden && verticalOverflow
            scrollView.hasHorizontalScroller = !hidden && horizontalOverflow
            scrollView.needsDisplay = true
        }
        if let scrollView = scrollViews.first {
            observe(scrollView)
        }
    }

    private func containingScrollViews() -> [NSScrollView] {
        var candidates: [NSScrollView] = []
        var ancestor = superview
        while let view = ancestor {
            if let scrollView = view as? NSScrollView {
                candidates.append(scrollView)
            }
            ancestor = view.superview
        }

        if let contentView = window?.contentView {
            collectScrollViews(in: contentView, into: &candidates)
        }

        var seen = Set<ObjectIdentifier>()
        let matching = candidates.filter { scrollView in
            guard let documentView = scrollView.documentView,
                  isDescendant(of: documentView) else { return false }
            return seen.insert(ObjectIdentifier(scrollView)).inserted
        }
        return matching.sorted { distance(to: $0.documentView) < distance(to: $1.documentView) }
    }

    private func collectScrollViews(in view: NSView, into result: inout [NSScrollView]) {
        if let scrollView = view as? NSScrollView {
            result.append(scrollView)
        }
        for subview in view.subviews {
            collectScrollViews(in: subview, into: &result)
        }
    }

    private func observe(_ scrollView: NSScrollView) {
        let clipView = scrollView.contentView
        let identifier = ObjectIdentifier(clipView)
        guard observedClipViewIDs.insert(identifier).inserted else { return }
        clipView.postsBoundsChangedNotifications = true
        let observer = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: clipView,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.refresh()
        }
        if boundsObserver == nil {
            boundsObserver = observer
        } else {
            additionalBoundsObservers.append(observer)
        }
    }

    private func distance(to ancestor: NSView?) -> Int {
        guard let ancestor else { return Int.max }
        var current: NSView? = self
        var depth = 0
        while let view = current {
            if view === ancestor { return depth }
            current = view.superview
            depth += 1
        }
        return Int.max
    }

    private func publishMetrics() {
        // Publish from the nearest enclosing scroll view only: a farther
        // ancestor's scroll view would otherwise overwrite the axis this
        // marker tracks (e.g. the vertical pane swallowing a horizontal
        // film roll's always-zero offset).
        guard let scrollView = ancestorScrollView else { return }
        publishScrollPosition(from: scrollView)
    }

    private func publishScrollPosition(from scrollView: NSScrollView) {
        guard let documentView = scrollView.documentView else { return }
        switch axis {
        case .vertical:
            let contentHeight = documentView.bounds.height
            let visibleRect = documentView.visibleRect
            let offset = documentView.isFlipped
                ? visibleRect.minY
                : contentHeight - visibleRect.maxY
            onScroll?(-max(0, offset))
        case .horizontal:
            onScroll?(max(0, documentView.visibleRect.minX))
        }
    }
}
