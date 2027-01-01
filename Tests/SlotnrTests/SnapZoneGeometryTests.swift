import Testing
import CoreGraphics
@testable import Slotnr

@Suite("SnapZone geometry")
struct SnapZoneGeometryTests {
    static let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)

    @Test("auto-align fills the usable display without overlapping")
    func autoAlignGrid() {
        let bounds = CGRect(x: -1200, y: 50, width: 1200, height: 900)
        #expect(AutoAlignGrid.frames(count: 0, in: bounds, gap: 0).isEmpty)
        for count in [1, 2, 3, 5, 8, 16, 64] {
            let frames = AutoAlignGrid.frames(count: count, in: bounds, gap: 0)
            #expect(frames.count == count)
            let area = frames.reduce(CGFloat.zero) { $0 + $1.width * $1.height }
            #expect(abs(area - bounds.width * bounds.height) < 0.01)
            for (index, frame) in frames.enumerated() {
                #expect(bounds.contains(frame))
                for other in frames.dropFirst(index + 1) {
                    let overlap = frame.intersection(other)
                    #expect(overlap.isNull || overlap.width * overlap.height < 0.001)
                }
            }
        }
        let three = AutoAlignGrid.frames(count: 3, in: bounds, gap: 0)
        #expect(three[2].width == bounds.width)
        let withGap = AutoAlignGrid.frames(count: 2, in: bounds, gap: 8)
        #expect(withGap[0].minX == bounds.minX + 8)
        #expect(withGap[1].minX - withGap[0].maxX == 8)
        #expect(withGap[1].maxX == bounds.maxX - 8)
    }

    @Test("exact frames for every zone at gap zero")
    func exactFramesGapZero() {
        let expected: [SnapZone: CGRect] = [
            .leftHalf: CGRect(x: 0, y: 0, width: 960, height: 1080),
            .rightHalf: CGRect(x: 960, y: 0, width: 960, height: 1080),
            .topHalf: CGRect(x: 0, y: 0, width: 1920, height: 540),
            .bottomHalf: CGRect(x: 0, y: 540, width: 1920, height: 540),
            .maximize: CGRect(x: 0, y: 0, width: 1920, height: 1080),
            .topLeftQuarter: CGRect(x: 0, y: 0, width: 960, height: 540),
            .topRightQuarter: CGRect(x: 960, y: 0, width: 960, height: 540),
            .bottomLeftQuarter: CGRect(x: 0, y: 540, width: 960, height: 540),
            .bottomRightQuarter: CGRect(x: 960, y: 540, width: 960, height: 540),
            .leftThird: CGRect(x: 0, y: 0, width: 640, height: 1080),
            .centerThird: CGRect(x: 640, y: 0, width: 640, height: 1080),
            .rightThird: CGRect(x: 1280, y: 0, width: 640, height: 1080),
            .leftTwoThirds: CGRect(x: 0, y: 0, width: 1280, height: 1080),
            .rightTwoThirds: CGRect(x: 640, y: 0, width: 1280, height: 1080),
            .center: CGRect(x: 268.8, y: 108, width: 1382.4, height: 864)
        ]
        for zone in SnapZone.allCases {
            let frame = zone.targetFrame(for: Self.screen)
            let exp = expected[zone]!
            #expect(abs(frame.minX - exp.minX) < 0.001, "\(zone) minX: \(frame.minX) != \(exp.minX)")
            #expect(abs(frame.minY - exp.minY) < 0.001, "\(zone) minY: \(frame.minY) != \(exp.minY)")
            #expect(abs(frame.width - exp.width) < 0.001, "\(zone) width: \(frame.width) != \(exp.width)")
            #expect(abs(frame.height - exp.height) < 0.001, "\(zone) height: \(frame.height) != \(exp.height)")
        }
    }

    @Test("edge-aware gap insets: full gap at screen edge, half gap between zones")
    func gapInsets() {
        // Subtle gap (8 px): leftHalf touches the left/top/bottom edges of the screen.
        let leftHalf = SnapZone.leftHalf.targetFrame(for: Self.screen, gap: 8)
        #expect(leftHalf == CGRect(x: 8, y: 8, width: 948, height: 1064))

        // rightHalf is interior on the left (meets leftHalf) but touches the right edge.
        let rightHalf = SnapZone.rightHalf.targetFrame(for: Self.screen, gap: 8)
        #expect(rightHalf == CGRect(x: 964, y: 8, width: 948, height: 1064))

        // Airy gap (16 px) scales the same way.
        let airyLeftHalf = SnapZone.leftHalf.targetFrame(for: Self.screen, gap: 16)
        #expect(airyLeftHalf == CGRect(x: 16, y: 16, width: 936, height: 1048))

        // Quarters: topLeftQuarter touches top+left edges (full gap), interior
        // right/bottom edges each take a half gap: 540 - 8 - 4 = 528.
        let topLeft = SnapZone.topLeftQuarter.targetFrame(for: Self.screen, gap: 8)
        #expect(topLeft == CGRect(x: 8, y: 8, width: 948, height: 528))

        // bottomRightQuarter touches bottom+right edges.
        let bottomRight = SnapZone.bottomRightQuarter.targetFrame(for: Self.screen, gap: 8)
        #expect(bottomRight == CGRect(x: 964, y: 544, width: 948, height: 528))

        // Maximize touches all four edges -> full gap all around.
        let maximized = SnapZone.maximize.targetFrame(for: Self.screen, gap: 8)
        #expect(maximized == CGRect(x: 8, y: 8, width: 1904, height: 1064))

        // Thirds with gap: interior thirds get half gaps on both sides.
        let centerThird = SnapZone.centerThird.targetFrame(for: Self.screen, gap: 8)
        #expect(centerThird == CGRect(x: 644, y: 8, width: 632, height: 1064))
        let rightThird = SnapZone.rightThird.targetFrame(for: Self.screen, gap: 8)
        #expect(rightThird == CGRect(x: 1284, y: 8, width: 628, height: 1064))

        // Flush gap is a no-op (identical to gap 0).
        #expect(SnapZone.leftHalf.targetFrame(for: Self.screen, gap: 0)
            == SnapZone.leftHalf.targetFrame(for: Self.screen))

        // The center zone currently ignores the gap entirely (early return in
        // targetFrame) — pinned as-is; if this becomes intentional gap handling,
        // update this expectation deliberately.
        #expect(SnapZone.center.targetFrame(for: Self.screen, gap: 8)
            == SnapZone.center.targetFrame(for: Self.screen, gap: 0))
    }

    @Test("every zone stays within the usable rect for all gap paddings")
    func zonesStayInsideScreen() {
        for zone in SnapZone.allCases {
            for gap in [0.0, 8.0, 16.0] {
                let frame = zone.targetFrame(for: Self.screen, gap: gap)
                #expect(frame.minX >= Self.screen.minX, "\(zone) gap \(gap): minX \(frame.minX) outside screen")
                #expect(frame.minY >= Self.screen.minY, "\(zone) gap \(gap): minY \(frame.minY) outside screen")
                #expect(frame.maxX <= Self.screen.maxX, "\(zone) gap \(gap): maxX \(frame.maxX) outside screen")
                #expect(frame.maxY <= Self.screen.maxY, "\(zone) gap \(gap): maxY \(frame.maxY) outside screen")
            }
        }
    }

    @Test("non-zero screen origin (second display) is respected")
    func nonZeroOrigin() {
        let secondDisplay = CGRect(x: 1920, y: 100, width: 1920, height: 1080)
        #expect(SnapZone.leftHalf.targetFrame(for: secondDisplay)
            == CGRect(x: 1920, y: 100, width: 960, height: 1080))
        #expect(SnapZone.rightHalf.targetFrame(for: secondDisplay, gap: 8)
            == CGRect(x: 1920 + 964, y: 108, width: 948, height: 1064))
        #expect(SnapZone.bottomHalf.targetFrame(for: secondDisplay)
            == CGRect(x: 1920, y: 100 + 540, width: 1920, height: 540))
    }

    @Test("odd screen sizes keep adjacent zones contiguous without overlap")
    func oddScreenSizes() {
        let odd = CGRect(x: 0, y: 0, width: 1919, height: 1079)
        let left = SnapZone.leftHalf.targetFrame(for: odd)
        let right = SnapZone.rightHalf.targetFrame(for: odd)
        #expect(abs(left.maxX - right.minX) < 0.0001, "halves must meet at the midline")
        #expect(left.maxX <= odd.maxX)

        let leftThird = SnapZone.leftThird.targetFrame(for: odd)
        let centerThird = SnapZone.centerThird.targetFrame(for: odd)
        let rightThird = SnapZone.rightThird.targetFrame(for: odd)
        #expect(abs(leftThird.maxX - centerThird.minX) < 0.0001)
        #expect(abs(centerThird.maxX - rightThird.minX) < 0.0001)
    }

    @Test("tiny zones are clamped to a minimum of 80x80")
    func minimumSizeClamp() {
        let tiny = CGRect(x: 0, y: 0, width: 120, height: 120)
        let leftHalf = SnapZone.leftHalf.targetFrame(for: tiny, gap: 16)
        #expect(leftHalf.width >= 80)
        #expect(leftHalf.height >= 80)
        #expect(leftHalf.minX >= tiny.minX)
        #expect(leftHalf.maxY <= tiny.maxY)
    }

    @Test("normalized preview rects stay within the unit square")
    func normalizedPreviewRects() {
        for zone in SnapZone.allCases {
            let rect = zone.normalizedPreviewRect
            #expect(rect.minX >= 0, "\(zone) minX \(rect.minX) below 0")
            #expect(rect.minY >= 0, "\(zone) minY \(rect.minY) below 0")
            #expect(rect.maxX <= 1, "\(zone) maxX \(rect.maxX) above 1")
            #expect(rect.maxY <= 1, "\(zone) maxY \(rect.maxY) above 1")
        }
        let quarters = [SnapZone.topLeftQuarter, .topRightQuarter, .bottomLeftQuarter, .bottomRightQuarter]
            .map { $0.normalizedPreviewRect.width * $0.normalizedPreviewRect.height }
        #expect(abs(quarters.reduce(0, +) - 1.0) < 0.001, "quarter rects must tile the unit square")
        let center = SnapZone.center.normalizedPreviewRect
        #expect(center == CGRect(x: 0.14, y: 0.1, width: 0.72, height: 0.8))
    }

    @Test("magnetic zone selection contains and approaches the nearest zone")
    func nearestMagneticZone() {
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let zones: [SnapZone] = [.leftHalf, .rightHalf]
        #expect(zones[0].targetFrame(for: screen).intersection(zones[1].targetFrame(for: screen)).isEmpty)
        #expect(SnapZone.nearestZone(to: CGPoint(x: 100, y: 500), in: screen, zones: zones) == .leftHalf)
        #expect(SnapZone.nearestZone(to: CGPoint(x: 1700, y: 100), in: screen, zones: zones) == .rightHalf)
        #expect(SnapZone.nearestZone(to: CGPoint(x: 958, y: 540), in: screen, zones: zones, threshold: -1) == nil)
        #expect(SnapZone.nearestZone(to: CGPoint(x: -100, y: 500), in: screen, zones: zones) == nil)
        #expect(SnapZone.nearestZone(to: CGPoint(x: 960, y: 1150), in: screen, zones: zones) == nil)
        #expect(SnapZone.nearestZone(to: CGPoint(x: 100, y: 100), in: screen, zones: []) == nil)
    }

    @Test("drag grid makes basic and custom positions independently selectable")
    func basicDragGrid() {
        for size in [CGSize(width: 1920, height: 1080), CGSize(width: 800, height: 1200)] {
            #expect(DragSnapGrid.frames(count: 0, in: size).isEmpty)
            for count in [1, 4, SnapZone.allCases.count, 100] {
                let frames = DragSnapGrid.frames(count: count, in: size)
                #expect(frames.count == count)
                for (index, frame) in frames.enumerated() {
                    #expect(CGRect(origin: .zero, size: size).contains(frame))
                    #expect(DragSnapGrid.index(at: CGPoint(x: frame.midX, y: frame.midY), count: count, in: size) == index)
                    for other in frames.dropFirst(index + 1) {
                        #expect(frame.intersection(other).isEmpty)
                    }
                }
                #expect(DragSnapGrid.index(at: .zero, count: count, in: size) == nil)
                if count > 1 {
                    #expect(DragSnapGrid.index(at: CGPoint(x: frames[0].maxX + DragSnapGrid.spacing / 2, y: frames[0].midY), count: count, in: size) == nil)
                }
            }
        }
    }
}
