import Testing
import CoreGraphics
@testable import Slotnr

@Suite("ScreenOrientation")
struct ScreenOrientationTests {
    @Test("wider frames are landscape")
    func landscape() {
        #expect(ScreenOrientation.from(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)) == .landscape)
    }

    @Test("taller frames are portrait")
    func portrait() {
        #expect(ScreenOrientation.from(frame: CGRect(x: 0, y: 0, width: 844, height: 1112)) == .portrait)
    }

    @Test("equal or near-equal dimensions are square")
    func square() {
        #expect(ScreenOrientation.from(frame: CGRect(x: 0, y: 0, width: 1000, height: 1000)) == .square)
        // Within the 1pt tolerance.
        #expect(ScreenOrientation.from(frame: CGRect(x: 0, y: 0, width: 1000, height: 1000.5)) == .square)
    }

    @Test("non-positive frames fall back to landscape")
    func nonPositiveFrame() {
        // CoreGraphics normalizes negative dimensions, so the degenerate cases
        // are zero width and zero height.
        #expect(ScreenOrientation.from(frame: CGRect.zero) == .landscape)
        #expect(ScreenOrientation.from(frame: CGRect(x: 0, y: 0, width: 10, height: 0)) == .landscape)
        #expect(ScreenOrientation.from(frame: CGRect(x: 0, y: 0, width: 0, height: 10)) == .landscape)
    }

    @Test("labels and icons are stable")
    func labelsAndIcons() {
        #expect(ScreenOrientation.landscape.label == "Landscape")
        #expect(ScreenOrientation.portrait.label == "Portrait")
        #expect(ScreenOrientation.square.label == "Square")
        #expect(ScreenOrientation.landscape.iconName == "rectangle")
        #expect(ScreenOrientation.portrait.iconName == "rectangle.portrait")
        #expect(ScreenOrientation.square.iconName == "square")
    }
}
