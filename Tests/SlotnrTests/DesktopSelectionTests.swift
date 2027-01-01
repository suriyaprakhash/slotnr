import Testing
import Foundation
import CoreGraphics
@testable import Slotnr

/// Unit tests for the dashboard's desktop selection resolution, which decides
/// which desktop the film roll, target window, and stage preview show when the
/// set of current spaces changes (e.g. the user switched desktops outside the
/// app, including on a secondary monitor).
@Suite("Desktop selection resolution")
struct DesktopSelectionTests {
    private let vm = DashboardViewModel.shared

    @Test("auto-align selects the active window's current display only")
    func autoAlignDisplaySelection() {
        func window(_ id: CGWindowID, _ x: CGFloat) -> DesktopWindow {
            DesktopWindow(id: id, spaceID: 1, ownerPID: 1, appName: "App", bundleId: "app",
                          windowName: "", frame: CGRect(x: x, y: 0, width: 100, height: 100), windowIndex: 0)
        }
        let leftBounds = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let rightBounds = CGRect(x: 1000, y: 0, width: 1000, height: 800)
        let active = window(1, 1200)
        let otherDisplay = window(2, 200)
        func desktop(_ id: Int64, current: Bool, bounds: CGRect) -> DesktopInfo {
            DesktopInfo(id: id, index: 0, displayIndex: 0, isCurrent: current,
                        isMultiDisplay: true, orientation: .landscape, displayBounds: bounds,
                        windows: [active, active, otherDisplay])
        }
        let inactive = desktop(3, current: false, bounds: rightBounds)
        let left = desktop(4, current: true, bounds: leftBounds)
        let right = desktop(5, current: true, bounds: rightBounds)
        #expect(WindowManager.autoAlignDesktop(in: [inactive, left, right], activeWindowID: active.id)?.id == right.id)
        #expect(WindowManager.autoAlignCandidates(in: right).map(\.id) == [active.id])
        #expect(WindowManager.autoAlignDesktop(in: [inactive], activeWindowID: active.id) == nil)
    }

    private func desktop(id: Int64, displayIndex: Int, isCurrent: Bool) -> DesktopInfo {
        DesktopInfo(
            id: id,
            index: 0,
            displayIndex: displayIndex,
            isCurrent: isCurrent,
            isMultiDisplay: true,
            orientation: .landscape,
            windows: []
        )
    }

    @Test("an existing pin wins while the current set is unchanged")
    func pinWinsWhenNothingChanged() {
        let desktops = [
            desktop(id: 1, displayIndex: 0, isCurrent: true),
            desktop(id: 2, displayIndex: 0, isCurrent: false)
        ]
        #expect(vm.resolvedSelectionID(
            in: desktops,
            pinnedID: 2,
            previousCurrentIDs: [1]
        ) == 2)
    }

    @Test("a vanished pin falls back to the current desktop")
    func vanishedPinFallsBackToCurrent() {
        let desktops = [
            desktop(id: 1, displayIndex: 0, isCurrent: true),
            desktop(id: 2, displayIndex: 0, isCurrent: false)
        ]
        #expect(vm.resolvedSelectionID(
            in: desktops,
            pinnedID: 3,
            previousCurrentIDs: [1]
        ) == 1)
    }

    @Test("selection follows the new current desktop after an outside space switch")
    func followsSpaceSwitch() {
        let desktops = [
            desktop(id: 1, displayIndex: 0, isCurrent: false),
            desktop(id: 2, displayIndex: 0, isCurrent: true)
        ]
        #expect(vm.resolvedSelectionID(
            in: desktops,
            pinnedID: 1,
            previousCurrentIDs: [1]
        ) == 2)
    }

    @Test("a multi-display switch picks the desktop on the display whose space changed")
    func multiDisplaySwitchPicksChangedDisplay() {
        let desktops = [
            desktop(id: 10, displayIndex: 0, isCurrent: false),
            desktop(id: 20, displayIndex: 1, isCurrent: false),
            desktop(id: 21, displayIndex: 1, isCurrent: true)
        ]
        #expect(vm.resolvedSelectionID(
            in: desktops,
            pinnedID: 10,
            previousCurrentIDs: [10, 20]
        ) == 21)
    }

    @Test("the preferred current desktop breaks ambiguity when nothing switched")
    func preferredCurrentBreaksAmbiguity() {
        let desktops = [
            desktop(id: 1, displayIndex: 0, isCurrent: true),
            desktop(id: 2, displayIndex: 1, isCurrent: true)
        ]
        #expect(vm.resolvedSelectionID(
            in: desktops,
            pinnedID: 3,
            previousCurrentIDs: [1, 2],
            preferredCurrentID: 2
        ) == 2)
    }

    @Test("a preferred id that is no longer current is ignored")
    func stalePreferredIsIgnored() {
        let desktops = [
            desktop(id: 1, displayIndex: 0, isCurrent: true),
            desktop(id: 2, displayIndex: 1, isCurrent: true)
        ]
        #expect(vm.resolvedSelectionID(
            in: desktops,
            pinnedID: nil,
            previousCurrentIDs: [1, 2],
            preferredCurrentID: 3
        ) == 1)
    }

    @Test("no desktops resolves to no selection")
    func emptyDesktops() {
        #expect(vm.resolvedSelectionID(
            in: [],
            pinnedID: nil,
            previousCurrentIDs: []
        ) == nil)
    }
    @Test("slot search matches display names and resolutions")
    func slotSearchMatchesDisplays() {
        let slot = LayoutSlot(
            id: 1,
            windows: [
                SavedWindow(bundleId: "com.apple.Safari", appName: "Safari", windowTitle: "Page", x: 0, y: 0, width: 800, height: 600, windowIndex: 0)
            ],
            displays: [
                SavedDisplay(displayIndex: 0, name: "Studio Display", width: 1920, height: 1080)
            ]
        )

        #expect(vm.matchesSlotSearch(slot, query: "studio display"))
        #expect(vm.matchesSlotSearch(slot, query: "1920 × 1080"))
        #expect(!vm.matchesSlotSearch(slot, query: "2560 × 1440"))
    }

    @Test("legacy slot search matches its saved resolution")
    func legacySlotSearchMatchesResolution() {
        let slot = LayoutSlot(
            id: 1,
            windows: [
                SavedWindow(bundleId: "com.apple.Safari", appName: "Safari", windowTitle: "Page", x: 0, y: 0, width: 800, height: 600, windowIndex: 0)
            ],
            screenWidth: 1920,
            screenHeight: 1080
        )

        #expect(vm.matchesSlotSearch(slot, query: "1920 × 1080"))
    }

    @Test("display tags filter slots without changing the text search")
    func displayTagFilterMatchesDisplays() {
        let slot = LayoutSlot(
            id: 1,
            windows: [
                SavedWindow(bundleId: "com.apple.Safari", appName: "Safari", windowTitle: "Page", x: 0, y: 0, width: 800, height: 600, windowIndex: 0)
            ],
            displays: [
                SavedDisplay(displayIndex: 0, name: "Studio Display", width: 1920, height: 1080)
            ]
        )

        #expect(vm.matchesSlotDisplayFilter(slot, value: "Studio Display"))
        #expect(vm.matchesSlotDisplayFilter(slot, value: "1920 × 1080"))
        #expect(!vm.matchesSlotDisplayFilter(slot, value: "2560 × 1440"))
        #expect(vm.matchesSlotDisplayFilter(slot, value: nil))
    }
}

@Suite("Stage preview aspect ratio")
struct StagePreviewAspectRatioTests {
    private let vm = DashboardViewModel.shared
    private let fallback = CGSize(width: 1440, height: 900)

    @Test("screen dimensions determine the preview aspect ratio")
    func screenRatios() {
        for size in [
            CGSize(width: 1920, height: 1080),
            CGSize(width: 1080, height: 1920),
            CGSize(width: 3440, height: 1440),
            CGSize(width: 1200, height: 1200)
        ] {
            #expect(vm.stagePreviewAspectRatio(referenceSize: size, fallbackSize: fallback) == size.width / size.height)
        }
    }

    @Test("missing or invalid dimensions use a valid fallback")
    func invalidDimensions() {
        let fallbackRatio = fallback.width / fallback.height
        for size: CGSize? in [nil, .zero, CGSize(width: CGFloat.infinity, height: 900)] {
            #expect(vm.stagePreviewAspectRatio(referenceSize: size, fallbackSize: fallback) == fallbackRatio)
        }
        let defaultSize = CGSize(width: 1512, height: 982)
        let defaultRatio = defaultSize.width / defaultSize.height
        #expect(vm.stagePreviewAspectRatio(referenceSize: nil, fallbackSize: .zero) == defaultRatio)
    }

    @Test("resolution is shown only for valid preview dimensions")
    func previewDimensions() {
        let dimensions = vm.stagePreviewDimensions(referenceSize: CGSize(width: 1080, height: 1920))
        #expect(dimensions?.width == 1080)
        #expect(dimensions?.height == 1920)
        #expect(vm.stagePreviewDimensions(referenceSize: nil)?.width == nil)
        #expect(vm.stagePreviewDimensions(referenceSize: .zero)?.width == nil)
        #expect(vm.stagePreviewDimensions(referenceSize: CGSize(width: CGFloat.infinity, height: 900))?.width == nil)
    }
}

@Suite("Sidebar scroll metrics")
struct SidebarScrollMetricsTests {
    private let vm = DashboardViewModel.shared

    @Test("short lists do not show a scrollbar")
    func shortListIsNotScrollable() {
        let metrics = vm.sidebarScrollMetrics(
            viewportHeight: 500,
            contentHeight: 300,
            scrollOffset: 0
        )

        #expect(!metrics.isScrollable)
        #expect(metrics.thumbHeight == 0)
    }

    @Test("the thumb starts at the top and reaches the bottom")
    func thumbTracksScrollRange() {
        let top = vm.sidebarScrollMetrics(
            viewportHeight: 400,
            contentHeight: 1000,
            scrollOffset: 0
        )
        let bottom = vm.sidebarScrollMetrics(
            viewportHeight: 400,
            contentHeight: 1000,
            scrollOffset: -600
        )

        #expect(top.isScrollable)
        #expect(top.thumbPosition == 0)
        #expect(bottom.thumbPosition == 400 - bottom.thumbHeight)
    }

    @Test("the thumb has a usable minimum height")
    func thumbHasMinimumHeight() {
        let metrics = vm.sidebarScrollMetrics(
            viewportHeight: 300,
            contentHeight: 5000,
            scrollOffset: -100
        )

        #expect(metrics.thumbHeight == 28)
    }

    @Test("highlighted dash follows scroll progress")
    func highlightedDashFollowsScrollProgress() {
        func tick(at offset: CGFloat) -> Int {
            vm.sidebarScrollActiveTick(
                viewportHeight: 400,
                contentHeight: 1000,
                scrollOffset: offset
            )
        }

        #expect(tick(at: 0) == 0)
        #expect(tick(at: -300) == 3)
        #expect(tick(at: -600) == 5)
    }
}