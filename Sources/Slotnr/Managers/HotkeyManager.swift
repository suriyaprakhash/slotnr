import Cocoa
import Carbon
import Combine

extension ShortcutModifiers {
    var eventFlags: NSEvent.ModifierFlags {
        var result: NSEvent.ModifierFlags = []
        if contains(.control) { result.insert(.control) }
        if contains(.option) { result.insert(.option) }
        if contains(.shift) { result.insert(.shift) }
        if contains(.command) { result.insert(.command) }
        return result
    }
}

public class HotkeyManager: ObservableObject {
    public static let shared = HotkeyManager()

    enum ShortcutGroup: Hashable {
        case recall, capture, window, autoAlign
    }

    static let autoAlignModifiers: ShortcutModifiers = [.control, .option, .shift]
    static let autoAlignHotkey: (id: UInt32, keyCode: UInt32) = (307, 0)

    static let windowHotkeys: [(id: UInt32, keyCode: UInt32)] = [
        (301, 123), // Left half
        (302, 124), // Right half
        (303, 126), // Maximize
        (304, 125), // Restore original size
        (305, 36),  // Maximize
        (306, 8)    // Center window
    ]
    
    private static let numberKeys: [(slot: Int, code: UInt32)] = [
        (1, 18), (2, 19), (3, 20), (4, 21), (5, 23),
        (6, 22), (7, 26), (8, 28), (9, 25)
    ]

    @Published private(set) var failedGroups: Set<ShortcutGroup> = []
    private var hotKeyRefs: [ShortcutGroup: [EventHotKeyRef]] = [:]
    private var eventHandler: EventHandlerRef?
    private var registrationGeneration: UInt32 = 0
    
    private init() {}
    
    public func registerHotkeys() {
        unregisterHotkeys()
        
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { (nextHandler, theEvent, userData) -> OSStatus in
                guard let theEvent = theEvent, let userData = userData else { return noErr }
                var hotKeyID = EventHotKeyID()
                let result = GetEventParameter(
                    theEvent,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                if result == noErr {
                    let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                    manager.handleHotKey(id: Int(hotKeyID.id))
                }
                return noErr
            },
            1,
            &eventType,
            selfPointer,
            &eventHandler
        )
        
        guard status == noErr else {
            failedGroups = [.recall, .capture, .window, .autoAlign]
            NSLog("Slotnr: Failed to install hotkey event handler: \(status)")
            return
        }
        
        let settings = AppSettings.shared
        _ = registerGroup(.recall, modifiers: settings.recallShortcutModifiers)
        _ = registerGroup(.capture, modifiers: settings.captureShortcutModifiers)
        _ = registerGroup(.window, modifiers: settings.windowShortcutModifiers)
        _ = registerGroup(.autoAlign, modifiers: Self.autoAlignModifiers)
    }

    static func carbonModifiers(_ modifiers: ShortcutModifiers) -> UInt32 {
        var result: UInt32 = 0
        if modifiers.contains(.control) { result |= UInt32(controlKey) }
        if modifiers.contains(.option) { result |= UInt32(optionKey) }
        if modifiers.contains(.shift) { result |= UInt32(shiftKey) }
        if modifiers.contains(.command) { result |= UInt32(cmdKey) }
        return result
    }

    static func prepareRegistrations<Token>(
        keys: [(id: UInt32, keyCode: UInt32)],
        register: ((id: UInt32, keyCode: UInt32)) -> Token?,
        unregister: (Token) -> Void
    ) -> [Token]? {
        var refs: [Token] = []
        for key in keys {
            guard let ref = register(key) else {
                refs.forEach(unregister)
                return nil
            }
            refs.append(ref)
        }
        return refs
    }

    func updateModifiers(_ modifiers: ShortcutModifiers, for group: ShortcutGroup) {
        guard group != .autoAlign else {
            NSLog("Slotnr: Auto-align shortcut uses fixed modifiers")
            return
        }
        let settings = AppSettings.shared
        guard modifiers.isValid,
              (group != .recall || modifiers != settings.captureShortcutModifiers),
              (group != .capture || modifiers != settings.recallShortcutModifiers) else {
            failedGroups.insert(group)
            NSLog("Slotnr: Invalid or conflicting shortcut modifiers for \(group)")
            return
        }
        let current: ShortcutModifiers
        switch group {
        case .recall: current = settings.recallShortcutModifiers
        case .capture: current = settings.captureShortcutModifiers
        case .window: current = settings.windowShortcutModifiers
        case .autoAlign: return
        }
        guard modifiers != current || hotKeyRefs[group] == nil else { return }
        guard registerGroup(group, modifiers: modifiers) else { return }
        switch group {
        case .recall: settings.recallShortcutModifiers = modifiers
        case .capture: settings.captureShortcutModifiers = modifiers
        case .window: settings.windowShortcutModifiers = modifiers
        case .autoAlign: return
        }
    }

    private func registerGroup(_ group: ShortcutGroup, modifiers: ShortcutModifiers) -> Bool {
        guard eventHandler != nil else {
            failedGroups.insert(group)
            NSLog("Slotnr: Cannot register \(group) shortcuts without an event handler")
            return false
        }
        let keys: [(id: UInt32, keyCode: UInt32)]
        switch group {
        case .recall: keys = Self.numberKeys.map { (UInt32(100 + $0.slot), $0.code) }
        case .capture: keys = Self.numberKeys.map { (UInt32(200 + $0.slot), $0.code) }
        case .window: keys = Self.windowHotkeys
        case .autoAlign: keys = [Self.autoAlignHotkey]
        }
        registrationGeneration = registrationGeneration % 1_000_000 + 1
        let idOffset = registrationGeneration * 1000
        guard let newRefs: [EventHotKeyRef] = Self.prepareRegistrations(keys: keys, register: { key in
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: OSType(0x534C5452), id: idOffset + key.id)
            let status = RegisterEventHotKey(key.keyCode, Self.carbonModifiers(modifiers), id, GetApplicationEventTarget(), 0, &ref)
            guard status == noErr, let ref else {
                NSLog("Slotnr: Failed to register \(group) shortcut key \(key.keyCode): \(status)")
                return nil
            }
            return ref
        }, unregister: { _ = UnregisterEventHotKey($0) }) else {
            failedGroups.insert(group)
            return false
        }
        for ref in hotKeyRefs[group] ?? [] { UnregisterEventHotKey(ref) }
        hotKeyRefs[group] = newRefs
        failedGroups.remove(group)
        return true
    }
    
    public func unregisterHotkeys() {
        for refs in hotKeyRefs.values {
            for ref in refs { UnregisterEventHotKey(ref) }
        }
        hotKeyRefs.removeAll()
        if let handler = eventHandler {
            RemoveEventHandler(handler)
            eventHandler = nil
        }
    }
    
    private func handleHotKey(id: Int) {
        DispatchQueue.main.async {
            let logicalID = id % 1000
            switch logicalID {
            case 101...109:
                let slotId = logicalID - 100
                SlotManager.shared.restoreLayout(from: slotId)
                
            case 201...209:
                let slotId = logicalID - 200
                SlotManager.shared.saveCurrentLayout(to: slotId)
                
            case 301:
                WindowManager.shared.snapActiveWindow(to: .leftHalf)
            case 302:
                WindowManager.shared.snapActiveWindow(to: .rightHalf)
            case 303:
                WindowManager.shared.snapActiveWindow(to: .maximize)
            case 304:
                WindowManager.shared.restoreOriginalWindowSize()
            case 305:
                WindowManager.shared.snapActiveWindow(to: .maximize)
            case 306:
                WindowManager.shared.snapActiveWindow(to: .center)
            case 307:
                WindowManager.shared.autoAlignCurrentDisplay()
                
            default:
                break
            }
        }
    }
}
