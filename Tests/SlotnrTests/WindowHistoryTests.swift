import Testing
import Foundation
import CoreGraphics
@testable import Slotnr

@Suite("WindowHistoryTracker")
struct WindowHistoryTests {
    private let tracker = WindowHistoryTracker.shared

    private func freshKey(_ label: String) -> String {
        "\(label)_\(UUID().uuidString)"
    }

    @Test("auto-align preserves the original and clears the previous snap zone")
    func autoAlignHistory() {
        let key = freshKey("auto-align")
        defer { tracker.removeHistory(for: key) }
        let original = CGRect(x: 10, y: 20, width: 500, height: 400)
        let aligned = CGRect(x: 0, y: 0, width: 300, height: 300)
        _ = tracker.recordPreSnapState(for: key, currentFrame: original, requestedZone: .leftHalf)
        tracker.recordAutoAlign(for: key, currentFrame: .zero, alignedFrame: aligned)
        #expect(tracker.getOriginalFrame(for: key) == original)
        #expect(tracker.getState(for: key)?.lastSnappedZone == nil)
        #expect(tracker.getState(for: key)?.lastSnappedFrame == aligned)
        let nextSnap = tracker.recordPreSnapState(for: key, currentFrame: aligned, requestedZone: .leftHalf)
        #expect(!nextSnap.shouldToggleBack)
    }

    @Test("first snap records the current frame as the original")
    func firstSnapRecordsOriginal() {
        let key = freshKey("first")
        defer { tracker.removeHistory(for: key) }

        let original = CGRect(x: 10, y: 20, width: 300, height: 200)
        let result = tracker.recordPreSnapState(for: key, currentFrame: original, requestedZone: .leftHalf)

        #expect(result.original == original)
        #expect(result.shouldToggleBack == false)
        #expect(tracker.getOriginalFrame(for: key) == original)
        #expect(tracker.getState(for: key)?.lastSnappedZone == .leftHalf)
    }

    @Test("snapping the same zone again toggles back to the original frame")
    func sameZoneTogglesBack() {
        let key = freshKey("toggle")
        defer { tracker.removeHistory(for: key) }

        let original = CGRect(x: 0, y: 0, width: 960, height: 1080)
        _ = tracker.recordPreSnapState(for: key, currentFrame: original, requestedZone: .leftHalf)

        // User clicks the same zone a second time -> restore original size.
        let result = tracker.recordPreSnapState(for: key, currentFrame: CGRect(x: 5, y: 5, width: 950, height: 1070), requestedZone: .leftHalf)

        #expect(result.original == original)
        #expect(result.shouldToggleBack == true)
        // History entry is cleared so the next snap starts fresh.
        #expect(tracker.getState(for: key) == nil)
        #expect(tracker.getOriginalFrame(for: key) == nil)
    }

    @Test("snapping a different zone keeps the original frame")
    func differentZoneKeepsOriginal() {
        let key = freshKey("different")
        defer { tracker.removeHistory(for: key) }

        let original = CGRect(x: 100, y: 100, width: 400, height: 300)
        _ = tracker.recordPreSnapState(for: key, currentFrame: original, requestedZone: .leftHalf)

        let result = tracker.recordPreSnapState(for: key, currentFrame: CGRect(x: 960, y: 0, width: 960, height: 1080), requestedZone: .rightHalf)

        #expect(result.original == original)
        #expect(result.shouldToggleBack == false)
        #expect(tracker.getState(for: key)?.lastSnappedZone == .rightHalf)
        #expect(tracker.getOriginalFrame(for: key) == original)
    }

    @Test("custom and basic snaps share the original frame and toggle independently")
    func customAndBasicSnapHistory() {
        let key = freshKey("custom")
        defer { tracker.removeHistory(for: key) }
        let original = CGRect(x: 10, y: 20, width: 400, height: 300)
        let zone = UUID()
        let layout = UUID()
        _ = tracker.recordPreSnapState(for: key, currentFrame: original, requestedZone: .leftHalf)
        let custom = tracker.recordPreSnapState(for: key, currentFrame: .zero, designerLayoutID: layout, designerZoneID: zone)
        #expect(custom.original == original)
        #expect(!custom.shouldToggleBack)
        #expect(tracker.getState(for: key)?.lastSnappedZone == nil)
        #expect(tracker.getState(for: key)?.lastDesignerZoneID == zone)
        let otherLayout = tracker.recordPreSnapState(for: key, currentFrame: .zero, designerLayoutID: UUID(), designerZoneID: zone)
        #expect(!otherLayout.shouldToggleBack)
        _ = tracker.recordPreSnapState(for: key, currentFrame: .zero, designerLayoutID: layout, designerZoneID: zone)
        let repeated = tracker.recordPreSnapState(for: key, currentFrame: .zero, designerLayoutID: layout, designerZoneID: zone)
        #expect(repeated.shouldToggleBack)
        #expect(repeated.original == original)
        #expect(tracker.getState(for: key) == nil)
        _ = tracker.recordPreSnapState(for: key, currentFrame: original, designerLayoutID: layout, designerZoneID: zone)
        _ = tracker.recordPreSnapState(for: key, currentFrame: .zero, requestedZone: .rightHalf)
        #expect(tracker.getState(for: key)?.lastDesignerZoneID == nil)
        #expect(tracker.getOriginalFrame(for: key) == original)
    }

    @Test("toggling back then snapping again re-records the frame at that moment")
    func snapAgainAfterToggle() {
        let key = freshKey("resnap")
        defer { tracker.removeHistory(for: key) }

        let original = CGRect(x: 0, y: 0, width: 960, height: 1080)
        _ = tracker.recordPreSnapState(for: key, currentFrame: original, requestedZone: .leftHalf)
        _ = tracker.recordPreSnapState(for: key, currentFrame: original, requestedZone: .leftHalf) // toggle back

        // After the toggle, the current frame is treated as the new original.
        let current = CGRect(x: 10, y: 20, width: 300, height: 200)
        let result = tracker.recordPreSnapState(for: key, currentFrame: current, requestedZone: .topHalf)

        #expect(result.original == current)
        #expect(result.shouldToggleBack == false)
        #expect(tracker.getOriginalFrame(for: key) == current)
    }

    @Test("dropping on the same zone again does not toggle back")
    func dragNeverToggles() {
        let key = freshKey("drag")
        defer { tracker.removeHistory(for: key) }
        let original = CGRect(x: 10, y: 20, width: 400, height: 300)
        let zone = UUID()
        let layout = UUID()

        _ = tracker.recordPreSnapState(for: key, currentFrame: original, requestedZone: .leftHalf, allowsToggle: false)
        let basic = tracker.recordPreSnapState(for: key, currentFrame: .zero, requestedZone: .leftHalf, allowsToggle: false)
        _ = tracker.recordPreSnapState(for: key, currentFrame: .zero, designerLayoutID: layout, designerZoneID: zone, allowsToggle: false)
        let custom = tracker.recordPreSnapState(for: key, currentFrame: .zero, designerLayoutID: layout, designerZoneID: zone, allowsToggle: false)

        #expect(!basic.shouldToggleBack)
        #expect(!custom.shouldToggleBack)
        #expect(tracker.getOriginalFrame(for: key) == original)
    }

    @Test("updateLastSnappedFrame only affects existing entries")
    func updateLastSnappedFrame() {
        let key = freshKey("update")
        defer { tracker.removeHistory(for: key) }

        let snapped = CGRect(x: 8, y: 8, width: 948, height: 1064)
        _ = tracker.recordPreSnapState(for: key, currentFrame: CGRect(x: 0, y: 0, width: 500, height: 400), requestedZone: .leftHalf)
        tracker.updateLastSnappedFrame(for: key, frame: snapped)

        #expect(tracker.getState(for: key)?.lastSnappedFrame == snapped)

        // Unknown key: no-op, must not create an entry.
        let unknown = freshKey("unknown")
        tracker.updateLastSnappedFrame(for: unknown, frame: snapped)
        #expect(tracker.getState(for: unknown) == nil)
    }

    @Test("removeHistory clears the entry")
    func removeHistory() {
        let key = freshKey("remove")
        _ = tracker.recordPreSnapState(for: key, currentFrame: CGRect(x: 0, y: 0, width: 500, height: 400), requestedZone: .maximize)
        #expect(tracker.getState(for: key) != nil)

        tracker.removeHistory(for: key)

        #expect(tracker.getState(for: key) == nil)
        #expect(tracker.getOriginalFrame(for: key) == nil)
    }

    @Test("different windows do not share history")
    func independentWindows() {
        let a = freshKey("windowA")
        let b = freshKey("windowB")
        defer {
            tracker.removeHistory(for: a)
            tracker.removeHistory(for: b)
        }

        let aFrame = CGRect(x: 0, y: 0, width: 960, height: 1080)
        let bFrame = CGRect(x: 10, y: 10, width: 500, height: 400)
        _ = tracker.recordPreSnapState(for: a, currentFrame: aFrame, requestedZone: .leftHalf)
        _ = tracker.recordPreSnapState(for: b, currentFrame: bFrame, requestedZone: .rightHalf)

        #expect(tracker.getOriginalFrame(for: a) == aFrame)
        #expect(tracker.getOriginalFrame(for: b) == bFrame)
        #expect(tracker.getState(for: a)?.lastSnappedZone == .leftHalf)
        #expect(tracker.getState(for: b)?.lastSnappedZone == .rightHalf)
    }
}
