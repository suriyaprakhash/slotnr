import Testing
import Foundation
@testable import Slotnr

@Suite("SavedLayout models")
struct SavedLayoutModelTests {
    @Test("SavedWindow id is deterministic from bundle, index and position")
    func savedWindowID() {
        let window = SavedWindow(
            bundleId: "com.apple.Safari",
            appName: "Safari",
            windowTitle: "Page",
            x: 10.9,
            y: 20.2,
            width: 300,
            height: 200,
            windowIndex: 2
        )
        // Int(x) / Int(y) truncation is part of the identifier contract.
        #expect(window.id == "com.apple.Safari_2_10_20")
    }

    @Test("LayoutSlot survives a Codable round trip")
    func codableRoundTrip() throws {
        let slot = LayoutSlot(
            id: 2,
            name: "Work",
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000),
            windows: [
                SavedWindow(bundleId: "com.apple.Safari", appName: "Safari", windowTitle: "a", x: 0, y: 0, width: 960, height: 1080, windowIndex: 0),
                SavedWindow(bundleId: "com.apple.Terminal", appName: "Terminal", windowTitle: "zsh", x: 960, y: 0, width: 960, height: 1080, windowIndex: 1)
            ],
            screenWidth: 1920,
            screenHeight: 1080,
            displays: [
                SavedDisplay(displayIndex: 0, name: "Studio Display", width: 1920, height: 1080),
                SavedDisplay(displayIndex: 1, name: "External Display", width: 2560, height: 1440)
            ]
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let data = try encoder.encode(slot)
        let back = try decoder.decode(LayoutSlot.self, from: data)

        #expect(back.id == slot.id)
        #expect(back.name == "Work")
        #expect(back.updatedAt == slot.updatedAt)
        #expect(back.windows == slot.windows)
        #expect(back.screenWidth == 1920)
        #expect(back.screenHeight == 1080)
        #expect(back.displays == slot.displays)
        #expect(back.displaySummary == "Studio Display · 1920 × 1080  |  External Display · 2560 × 1440")
        #expect(back.isEmpty == false)
    }

    @Test("older saved JSON without screen-size fields still decodes")
    func legacyJSONWithoutScreenSizes() throws {
        // Shape of slots.json written before screenWidth/screenHeight existed.
        let json = """
        [
          {
            "id": 1,
            "name": "Work",
            "updatedAt": null,
            "windows": [
              {
                "bundleId": "com.apple.Terminal",
                "appName": "Terminal",
                "windowTitle": "zsh",
                "x": 0,
                "y": 0,
                "width": 800,
                "height": 600,
                "windowIndex": 0
              }
            ]
          }
        ]
        """
        let slots = try JSONDecoder().decode([LayoutSlot].self, from: json.data(using: .utf8)!)

        #expect(slots.count == 1)
        #expect(slots[0].id == 1)
        #expect(slots[0].screenWidth == nil)
        #expect(slots[0].screenHeight == nil)
        #expect(slots[0].displays == nil)
        #expect(slots[0].displaySummary.isEmpty)
        #expect(slots[0].windows.count == 1)
        #expect(slots[0].windows[0].bundleId == "com.apple.Terminal")
    }

    @Test("slots without monitor metadata still show their saved resolution")
    func legacyDisplaySummary() {
        let slot = LayoutSlot(
            id: 1,
            windows: [
                SavedWindow(bundleId: "com.apple.Safari", appName: "Safari", windowTitle: "Page", x: 0, y: 0, width: 800, height: 600, windowIndex: 0)
            ],
            screenWidth: 1920,
            screenHeight: 1080
        )

        #expect(slot.displaySummary == "Saved display · 1920 × 1080")
    }

    @Test("appSummary reports empty slots")
    func appSummaryEmpty() {
        #expect(LayoutSlot(id: 1).appSummary == "No apps saved")
    }

    @Test("appSummary lists a single app and counts its extra windows")
    func appSummarySingleApp() {
        let slot = LayoutSlot(
            id: 1,
            windows: [
                SavedWindow(bundleId: "com.apple.Safari", appName: "Safari", windowTitle: "a", x: 0, y: 0, width: 100, height: 100, windowIndex: 0),
                SavedWindow(bundleId: "com.apple.Safari", appName: "Safari", windowTitle: "b", x: 0, y: 0, width: 100, height: 100, windowIndex: 1)
            ]
        )
        // Two windows, one unique app -> "Safari (+1)".
        #expect(slot.appSummary == "Safari (+1)")
    }

    @Test("appSummary shows up to four unique apps")
    func appSummaryUpToFourApps() {
        let apps = ["Safari", "Terminal", "Xcode", "Mail"]
        let slot = LayoutSlot(
            id: 1,
            windows: apps.enumerated().map { index, app in
                SavedWindow(bundleId: "com.example.\(app)", appName: app, windowTitle: "w", x: Double(index), y: 0, width: 100, height: 100, windowIndex: index)
            }
        )
        let summary = slot.appSummary
        for app in apps {
            #expect(summary.contains(app), "summary \(summary) missing \(app)")
        }
        // Exactly 4 unique apps, 4 windows -> no overflow suffix.
        #expect(summary.hasSuffix("(+1)") == false)
    }

    @Test("appSummary adds the overflow count beyond the unique apps")
    func appSummaryOverflow() {
        // 6 windows, 4 unique apps -> suffix is windows.count - uniqueCount = +2
        // (pinned current behavior).
        let windows: [SavedWindow] = [
            SavedWindow(bundleId: "com.a", appName: "Safari", windowTitle: "1", x: 0, y: 0, width: 1, height: 1, windowIndex: 0),
            SavedWindow(bundleId: "com.a", appName: "Safari", windowTitle: "2", x: 1, y: 0, width: 1, height: 1, windowIndex: 1),
            SavedWindow(bundleId: "com.a", appName: "Safari", windowTitle: "3", x: 2, y: 0, width: 1, height: 1, windowIndex: 2),
            SavedWindow(bundleId: "com.b", appName: "Terminal", windowTitle: "1", x: 3, y: 0, width: 1, height: 1, windowIndex: 0),
            SavedWindow(bundleId: "com.c", appName: "Xcode", windowTitle: "1", x: 4, y: 0, width: 1, height: 1, windowIndex: 0),
            SavedWindow(bundleId: "com.d", appName: "Mail", windowTitle: "1", x: 5, y: 0, width: 1, height: 1, windowIndex: 0)
        ]
        let slot = LayoutSlot(id: 1, windows: windows)
        #expect(slot.appSummary.hasSuffix("(+2)"))
        for app in ["Safari", "Terminal", "Xcode", "Mail"] {
            #expect(slot.appSummary.contains(app))
        }
    }

    @Test("default naming and empty state")
    func defaults() {
        let slot = LayoutSlot(id: 3)
        #expect(slot.name == "Slot 3")
        #expect(slot.isEmpty)
        #expect(slot.formattedDate == "Empty")
    }
}
