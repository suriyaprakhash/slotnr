import Testing
import Foundation
@testable import Slotnr

/// Unit tests for the dashboard's desktop selection resolution, which decides
/// which desktop the film roll, target window, and stage preview show when the
/// set of current spaces changes (e.g. the user switched desktops outside the
/// app, including on a secondary monitor).
@Suite("Desktop selection resolution")
struct DesktopSelectionTests {
    private let vm = DashboardViewModel.shared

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