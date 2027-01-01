import Foundation
import Testing
import CoreGraphics
@testable import Slotnr

@Suite("Launch-time snap target")
struct SnapTargetTests {
    private func window(pid: Int32, layer: Int) -> [String: Any] {
        [kCGWindowOwnerPID as String: pid, kCGWindowLayer as String: layer]
    }

    @Test("keeps front-to-back order, skipping overlays and Slotnr's own windows")
    func candidateOwners() {
        let windows = [
            window(pid: 1, layer: 25),
            window(pid: 2, layer: 0),
            window(pid: 3, layer: 0),
            window(pid: 4, layer: 0)
        ]

        #expect(WindowManager.candidatePIDs(in: windows, excluding: 2) == [3, 4])
    }

    @Test("drag snapping is blocked until every macOS drag tiling option is off")
    func systemDragTiling() {
        guard #available(macOS 15, *) else { return }

        #expect(WindowManager.enabledSystemDragTiling(read: { _ in nil }) == [.screenEdges, .menuBar, .optionKey])
        #expect(WindowManager.enabledSystemDragTiling(read: { $0 == "EnableTilingOptionAccelerator" }) == [.optionKey])
        #expect(WindowManager.enabledSystemDragTiling(read: { _ in false }).isEmpty)
    }
}
