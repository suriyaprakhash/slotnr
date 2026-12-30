import Testing
@testable import Slotnr

@Suite("Window shortcuts")
struct HotkeyManagerTests {
    @Test("basic window shortcuts remain registered")
    func windowShortcuts() {
        let shortcuts = HotkeyManager.windowHotkeys
        let expected: [(UInt32, UInt32)] = [
            (301, 123), (302, 124), (303, 126),
            (304, 125), (305, 36), (306, 8)
        ]
        #expect(shortcuts.count == expected.count)
        for (id, keyCode) in expected {
            #expect(shortcuts.contains { $0.id == id && $0.keyCode == keyCode })
        }
    }
}
