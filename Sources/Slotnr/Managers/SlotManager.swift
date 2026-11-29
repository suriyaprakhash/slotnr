import Cocoa
import ApplicationServices

public class SlotManager: ObservableObject {
    public static let shared = SlotManager()
    public static let maxSlotCount = 25
    public static let quickShortcutSlotCount = 9
    
    @Published public var slots: [LayoutSlot] = []
    @Published public var editingSlotId: Int? = nil
    @Published public var editingName: String = ""
    
    private let fileURL: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("Slotnr", isDirectory: true)
        let fm = FileManager.default
        if !fm.fileExists(atPath: dir.path) {
            // Move the pre-rebrand "Slotr" directory so existing layouts carry over.
            let legacyDir = appSupport.appendingPathComponent("Slotr", isDirectory: true)
            if fm.fileExists(atPath: legacyDir.path) {
                do {
                    try fm.moveItem(at: legacyDir, to: dir)
                } catch {
                    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                }
            } else {
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            }
        }
        return dir.appendingPathComponent("slots.json")
    }()
    
    private init() {
        loadSlots()
    }
    
    // MARK: - Persistence
    
    public func loadSlots() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // 1. Try loading from UserDefaults first (always accessible on macOS).
        //    Falls back through the pre-rebrand "slotr" keys, including the
        //    old bundle identifier's defaults domain.
        let savedData = UserDefaults.standard.data(forKey: "slotnr_saved_slots")
            ?? UserDefaults.standard.data(forKey: "slotr_saved_slots")
            ?? UserDefaults(suiteName: "com.antigravity.slotr")?.data(forKey: "slotr_saved_slots")
            ?? UserDefaults.standard.data(forKey: "macsnap_saved_slots")
        if let data = savedData,
           let decoded = try? decoder.decode([LayoutSlot].self, from: data) {
            self.slots = decoded.filter { !$0.isEmpty }
            saveSlots()
            return
        }
        
        // 2. Try loading from Application Support file
        do {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                let data = try Data(contentsOf: fileURL)
                let decoded = try decoder.decode([LayoutSlot].self, from: data)
                self.slots = decoded.filter { !$0.isEmpty }
                saveSlots()
                return
            }
        } catch {
            print("Slotnr: Could not load slots from file: \(error)")
        }
        
        self.slots = []
        saveSlots()
    }
    
    public func saveSlots() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(slots)
            
            // 1. Always save to UserDefaults (guaranteed to succeed with zero permission issues)
            UserDefaults.standard.set(data, forKey: "slotnr_saved_slots")
            
            // 2. Also try writing to Application Support if available
            try? data.write(to: fileURL, options: .atomic)
        } catch {
            print("Slotnr: Failed to encode slots: \(error)")
        }
    }
    
    // MARK: - Slot Actions
    
    public func slot(for id: Int) -> LayoutSlot? {
        slots.first(where: { $0.id == id })
    }

    public func nextSlotID() -> Int? {
        guard slots.count < Self.maxSlotCount else { return nil }
        let usedIDs = Set(slots.map(\.id))
        return (1...Self.maxSlotCount).first { !usedIDs.contains($0) }
    }

    @discardableResult
    public func moveSlot(id: Int, before destinationID: Int) -> Bool {
        guard let sourceIndex = slots.firstIndex(where: { $0.id == id }),
              let destinationIndex = slots.firstIndex(where: { $0.id == destinationID }),
              sourceIndex != destinationIndex else {
            return false
        }

        let slot = slots.remove(at: sourceIndex)
        let insertionIndex = sourceIndex < destinationIndex ? destinationIndex - 1 : destinationIndex
        slots.insert(slot, at: insertionIndex)
        saveSlots()
        return true
    }
    
    @discardableResult
    public func saveCurrentLayout(to slotId: Int) -> Bool {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return false
        }
        
        let capturedWindows = captureOnScreenWindows()
        return storeWindows(capturedWindows, to: slotId, hudMessage: "Slot \(slotId) Saved (\(capturedWindows.count) Windows)")
    }
    
    /// Stores an already-captured window list into a slot.
    /// Shared by the on-screen capture path and the desktop "Slot It" path.
    @discardableResult
    public func storeWindows(_ windows: [SavedWindow], to slotId: Int, hudMessage: String) -> Bool {
        guard slotId > 0 else { return false }
        guard !windows.isEmpty else {
            HUDOverlay.shared.show(message: "No windows to save", icon: "macwindow")
            return false
        }
        let index: Int
        if let existingIndex = slots.firstIndex(where: { $0.id == slotId }) {
            index = existingIndex
        } else {
            guard slotId <= Self.maxSlotCount, slots.count < Self.maxSlotCount else {
                HUDOverlay.shared.show(message: "You can save up to \(Self.maxSlotCount) workspaces", icon: "exclamationmark.triangle")
                return false
            }
            slots.append(LayoutSlot(id: slotId))
            index = slots.count - 1
        }
        
        let screen = NSScreen.main ?? NSScreen.screens.first
        let sWidth = screen?.frame.width ?? 0
        let sHeight = screen?.frame.height ?? 0
        
        slots[index].windows = windows
        slots[index].updatedAt = Date()
        slots[index].screenWidth = Double(sWidth)
        slots[index].screenHeight = Double(sHeight)
        
        saveSlots()
        
        HUDOverlay.shared.show(message: hudMessage, icon: "tray.and.arrow.down.fill")
        return true
    }
    
    /// Saves a desktop's window list (captured by DesktopManager) into a slot.
    @discardableResult
    public func saveDesktopWindows(_ windows: [SavedWindow], to slotId: Int, desktopLabel: String) -> Bool {
        storeWindows(
            windows,
            to: slotId,
            hudMessage: "\(desktopLabel) → Slot \(slotId) (\(windows.count) Windows)"
        )
    }
    
    /// Captures the frames of all on-screen app windows via Accessibility.
    private func captureOnScreenWindows() -> [SavedWindow] {
        var capturedWindows: [SavedWindow] = []
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular &&
            $0.bundleIdentifier != Bundle.main.bundleIdentifier
        }
        
        for app in apps {
            let pid = app.processIdentifier
            let appElement = AXUIElementCreateApplication(pid)
            
            var windowsRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
                  let windowList = windowsRef as? [AXUIElement] else {
                continue
            }
            
            for (winIdx, win) in windowList.enumerated() {
                // Verify window role
                var roleRef: CFTypeRef?
                if AXUIElementCopyAttributeValue(win, kAXRoleAttribute as CFString, &roleRef) == .success,
                   let role = roleRef as? String, role != (kAXWindowRole as String) {
                    continue
                }
                
                // Skip minimized windows
                var minRef: CFTypeRef?
                if AXUIElementCopyAttributeValue(win, kAXMinimizedAttribute as CFString, &minRef) == .success,
                   let isMin = minRef as? Bool, isMin {
                    continue
                }
                
                guard let frame = WindowManager.shared.getWindowFrame(win),
                      frame.width > 80, frame.height > 80 else {
                    continue
                }
                
                let title = WindowManager.shared.getWindowTitle(win)
                let saved = SavedWindow(
                    bundleId: app.bundleIdentifier ?? "",
                    appName: app.localizedName ?? "App",
                    windowTitle: title,
                    x: Double(frame.origin.x),
                    y: Double(frame.origin.y),
                    width: Double(frame.size.width),
                    height: Double(frame.size.height),
                    windowIndex: winIdx
                )
                capturedWindows.append(saved)
            }
        }
        
        return capturedWindows
    }
    
    @discardableResult
    public func restoreLayout(from slotId: Int) -> Bool {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return false
        }
        
        guard let slot = slots.first(where: { $0.id == slotId }) else { return false }
        
        if slot.isEmpty {
            HUDOverlay.shared.show(message: "Slot \(slotId) is empty", icon: "exclamationmark.triangle")
            return false
        }

        let desktopManager = DesktopManager.shared
        guard let destination = desktopManager.currentDesktopForRecall() else {
            HUDOverlay.shared.show(message: "Could not identify the current desktop", icon: "exclamationmark.triangle")
            return false
        }

        var seenWindowIDs = Set<CGWindowID>()
        let unrelatedWindows = destination.windows.filter {
            !isIncludedInLayout($0, savedWindows: slot.windows)
                && seenWindowIDs.insert($0.id).inserted
        }
        guard confirmClosingUnrelatedWindows(unrelatedWindows) else { return false }

        let windowManager = WindowManager.shared
        var closeFailureCount = 0
        for desktopWindow in unrelatedWindows {
            guard let window = windowManager.accessibilityWindow(for: desktopWindow),
                  windowManager.closeWindow(window) else {
                closeFailureCount += 1
                continue
            }
        }

        desktopManager.refresh()
        var startedCount = 0
        var failedCount = 0
        
        for savedWin in slot.windows {
            // Find running app
            let targetApp = NSWorkspace.shared.runningApplications.first {
                if savedWin.bundleId.isEmpty {
                    return $0.localizedName == savedWin.appName
                }
                return $0.bundleIdentifier == savedWin.bundleId
            }
            
            // If app isn't running, attempt to launch it if enabled in Settings
            if targetApp == nil, !savedWin.bundleId.isEmpty, AppSettings.shared.autoLaunchClosedApps {
                if let appUrl = NSWorkspace.shared.urlForApplication(withBundleIdentifier: savedWin.bundleId) {
                    let config = NSWorkspace.OpenConfiguration()
                    config.activates = false
                    NSWorkspace.shared.openApplication(at: appUrl, configuration: config) { app, error in
                        DispatchQueue.main.async {
                            guard let app else {
                                let detail = error?.localizedDescription ?? "The application did not launch."
                                HUDOverlay.shared.show(message: "Could not open \(savedWin.appName): \(detail)", icon: "exclamationmark.triangle")
                                return
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                desktopManager.refresh()
                                guard self.restoreWindow(savedWin, in: app, onSpace: destination.id) else {
                                    HUDOverlay.shared.show(message: "Could not restore \(savedWin.appName)'s window", icon: "exclamationmark.triangle")
                                    return
                                }
                                desktopManager.refresh()
                            }
                        }
                    }
                    startedCount += 1
                    continue
                }
            }
            
            if let app = targetApp {
                if restoreWindow(savedWin, in: app, onSpace: destination.id) {
                    startedCount += 1
                } else {
                    failedCount += 1
                }
            } else {
                failedCount += 1
            }
        }
        
        var status = failedCount == 0
            ? "Slot \(slotId) Recall Started (\(startedCount) Windows)"
            : "Slot \(slotId): Started \(startedCount) of \(slot.windows.count) Windows"
        if closeFailureCount > 0 {
            status += " · \(closeFailureCount) unrelated windows could not be closed"
        }
        HUDOverlay.shared.show(message: status, icon: failedCount == 0 ? "bolt.fill" : "exclamationmark.triangle")
        
        WindowManager.shared.refreshTargetWindow()
        desktopManager.refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            WindowManager.shared.refreshTargetWindow()
            desktopManager.refresh()
        }
        
        if AppSettings.shared.hideWindowAfterRecall {
            DispatchQueue.main.async {
                AppDelegate.shared?.hideMainWindow()
            }
        }
        return true
    }

    private func isIncludedInLayout(_ window: DesktopWindow, savedWindows: [SavedWindow]) -> Bool {
        savedWindows.contains { saved in
            if !saved.bundleId.isEmpty, !window.bundleId.isEmpty {
                return saved.bundleId == window.bundleId
            }
            return saved.appName == window.appName
        }
    }

    private func confirmClosingUnrelatedWindows(_ windows: [DesktopWindow]) -> Bool {
        guard !windows.isEmpty else { return true }

        let listedWindows = windows.prefix(12).map { window in
            if window.windowName.isEmpty || window.windowName == window.appName {
                return "• \(window.appName)"
            }
            return "• \(window.appName) — \(window.windowName)"
        }
        let remainingCount = windows.count - listedWindows.count
        let additionalWindows = remainingCount > 0 ? "\n• And \(remainingCount) more" : ""

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Close unrelated windows on this desktop?"
        alert.informativeText = """
        \(listedWindows.joined(separator: "\n"))\(additionalWindows)

        Only these windows will be closed; their apps and windows on other desktops stay open.
        """
        alert.addButton(withTitle: "Close Windows & Recall")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func restoreWindow(_ savedWin: SavedWindow, in app: NSRunningApplication, onSpace spaceID: Int64) -> Bool {
        let pid = app.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)
        
        var windowsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
              let windowList = windowsRef as? [AXUIElement], !windowList.isEmpty else {
            return false
        }
        
        let frame = CGRect(x: savedWin.x, y: savedWin.y, width: savedWin.width, height: savedWin.height)
        let titleMatches = savedWin.windowTitle.isEmpty
            ? []
            : windowList.filter { WindowManager.shared.getWindowTitle($0) == savedWin.windowTitle }
        let candidates = titleMatches.isEmpty ? windowList : titleMatches
        let targetWin = candidates.min {
            frameDistance(of: $0, from: frame) < frameDistance(of: $1, from: frame)
        } ?? windowList[min(max(savedWin.windowIndex, 0), windowList.count - 1)]
        
        // If minimized, unminimize it
        var isMinRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(targetWin, kAXMinimizedAttribute as CFString, &isMinRef) == .success,
           let isMin = isMinRef as? Bool, isMin {
            AXUIElementSetAttributeValue(targetWin, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }

        DesktopManager.shared.refresh()
        guard let windowID = DesktopManager.shared.windowID(for: app, accessibilityWindow: targetWin),
              DesktopManager.shared.moveWindow(windowID, toSpaceID: spaceID) else {
            return false
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            self.finishMovingWindow(
                windowID,
                toSpaceID: spaceID,
                frame: frame,
                accessibilityWindow: targetWin,
                appName: savedWin.appName,
                moveRetriesRemaining: 4
            )
        }
        return true
    }

    private func finishMovingWindow(
        _ windowID: CGWindowID,
        toSpaceID spaceID: Int64,
        frame: CGRect,
        accessibilityWindow: AXUIElement,
        appName: String,
        moveRetriesRemaining: Int
    ) {
        let desktopManager = DesktopManager.shared
        desktopManager.refresh()
        guard desktopManager.window(windowID, isOnSpaceID: spaceID) else {
            guard moveRetriesRemaining > 0,
                  desktopManager.moveWindow(windowID, toSpaceID: spaceID) else {
                HUDOverlay.shared.show(message: "Could not move \(appName) to the current desktop", icon: "exclamationmark.triangle")
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                self.finishMovingWindow(
                    windowID,
                    toSpaceID: spaceID,
                    frame: frame,
                    accessibilityWindow: accessibilityWindow,
                    appName: appName,
                    moveRetriesRemaining: moveRetriesRemaining - 1
                )
            }
            return
        }

        applyFrame(
            frame,
            to: accessibilityWindow,
            appName: appName,
            retriesRemaining: 2,
            stabilityCheckRemaining: 1
        )
    }

    private func applyFrame(
        _ frame: CGRect,
        to window: AXUIElement,
        appName: String,
        retriesRemaining: Int,
        stabilityCheckRemaining: Int
    ) {
        let manager = WindowManager.shared
        manager.setWindowFrame(window, frame: frame)
        if let actualFrame = manager.getWindowFrame(window), framesMatch(actualFrame, frame) {
            guard stabilityCheckRemaining > 0 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                guard let settledFrame = manager.getWindowFrame(window),
                      self.framesMatch(settledFrame, frame) else {
                    self.applyFrame(
                        frame,
                        to: window,
                        appName: appName,
                        retriesRemaining: 2,
                        stabilityCheckRemaining: 0
                    )
                    return
                }
            }
            return
        }
        guard retriesRemaining > 0 else {
            HUDOverlay.shared.show(message: "Could not restore \(appName)'s window position or size", icon: "exclamationmark.triangle")
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            self.applyFrame(
                frame,
                to: window,
                appName: appName,
                retriesRemaining: retriesRemaining - 1,
                stabilityCheckRemaining: stabilityCheckRemaining
            )
        }
    }

    private func framesMatch(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        let tolerance: CGFloat = 0.5
        return abs(lhs.minX - rhs.minX) <= tolerance
            && abs(lhs.minY - rhs.minY) <= tolerance
            && abs(lhs.width - rhs.width) <= tolerance
            && abs(lhs.height - rhs.height) <= tolerance
    }

    private func frameDistance(of window: AXUIElement, from frame: CGRect) -> CGFloat {
        guard let actualFrame = WindowManager.shared.getWindowFrame(window) else {
            return .greatestFiniteMagnitude
        }
        return abs(actualFrame.minX - frame.minX)
            + abs(actualFrame.minY - frame.minY)
            + abs(actualFrame.width - frame.width)
            + abs(actualFrame.height - frame.height)
    }
    
    public func clearSlot(slotId: Int) {
        guard let index = slots.firstIndex(where: { $0.id == slotId }) else { return }
        slots.remove(at: index)
        if editingSlotId == slotId {
            cancelEditing()
        }
        saveSlots()
        HUDOverlay.shared.show(message: "Removed Slot \(slotId)", icon: "trash")
    }
    
    public func renameSlot(slotId: Int, newName: String) {
        guard let index = slots.firstIndex(where: { $0.id == slotId }) else { return }
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        slots[index].name = trimmed.isEmpty ? "Slot \(slotId)" : trimmed
        saveSlots()
    }
    
    public func startEditing(slot: LayoutSlot) {
        editingSlotId = slot.id
        editingName = slot.name
    }
    
    public func commitEditing() {
        guard let id = editingSlotId else { return }
        renameSlot(slotId: id, newName: editingName)
        editingSlotId = nil
        editingName = ""
    }
    
    public func cancelEditing() {
        editingSlotId = nil
        editingName = ""
    }
}
