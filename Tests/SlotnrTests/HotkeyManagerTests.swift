import Testing
import Carbon
@testable import Slotnr

@Suite("Window shortcuts")
struct HotkeyManagerTests {
    @Test("auto-align has its own fixed shortcut")
    func autoAlignShortcut() {
        #expect(HotkeyManager.autoAlignHotkey.id == 307)
        #expect(HotkeyManager.autoAlignHotkey.keyCode == 0)
        #expect(HotkeyManager.carbonModifiers(HotkeyManager.autoAlignModifiers) == UInt32(controlKey | optionKey | shiftKey))
        #expect(!HotkeyManager.windowHotkeys.contains { $0.id == HotkeyManager.autoAlignHotkey.id })
    }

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

    @Test("custom modifiers map to macOS hotkeys and menu shortcuts")
    func modifierMapping() {
        let modifiers: ShortcutModifiers = [.command, .option, .shift]
        #expect(HotkeyManager.carbonModifiers(modifiers) == UInt32(cmdKey | optionKey | shiftKey))
        #expect(modifiers.eventFlags == [.command, .option, .shift])
        #expect(modifiers.symbolComponents == ["⌥", "⇧", "⌘"])
    }

    @Test("failed shortcut registration releases only the newly registered keys")
    func registrationRollback() {
        let keys: [(id: UInt32, keyCode: UInt32)] = [(1, 10), (2, 20), (3, 30)]
        var released: [UInt32] = []
        let refs: [UInt32]? = HotkeyManager.prepareRegistrations(keys: keys, register: { key in
            key.id == 3 ? nil : key.id
        }, unregister: { released.append($0) })
        #expect(refs == nil)
        #expect(released == [1, 2])
    }
}
