import Cocoa
import ApplicationServices

public class SlotManager: ObservableObject {
    public static let shared = SlotManager()
    public static let maxSlotCount = 25
    public static let quickShortcutSlotCount = 9
    
    @Published public var slots: [LayoutSlot] = []
    @Published public var editingSlotId: Int? = nil
    @Published public var editingName: String = ""
    
    private let defaults: UserDefaults
    private let legacyDefaults: UserDefaults
    private let fileURL: URL
    
    /// Internal injectable initializer (used by tests); the app keeps using
    /// `SlotManager.shared`, which uses the real Application Support directory
    /// and `UserDefaults.standard`.
    init(appSupportRoot: URL = SlotManager.defaultAppSupportRoot(), defaults: UserDefaults = .standard, legacyDefaults: UserDefaults? = nil) {
        self.defaults = defaults
        self.legacyDefaults = legacyDefaults ?? UserDefaults(suiteName: "com.antigravity.slotr") ?? .standard
        self.fileURL = Self.makeFileURL(in: appSupportRoot)
        loadSlots()
    }
    
    private static func defaultAppSupportRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    }
    
    private static func makeFileURL(in appSupportRoot: URL) -> URL {
        let dir = appSupportRoot.appendingPathComponent("Slotnr", isDirectory: true)
        let fm = FileManager.default
        if !fm.fileExists(atPath: dir.path) {
            // Move the pre-rebrand "Slotr" directory so existing layouts carry over.
            let legacyDir = appSupportRoot.appendingPathComponent("Slotr", isDirectory: true)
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
    }
    
    // MARK: - Persistence
    
    public func loadSlots() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // 1. Try loading from UserDefaults first (always accessible on macOS).
        //    Falls back through the pre-rebrand "slotr" keys, including the
        //    old bundle identifier's defaults domain.
        let savedData = defaults.data(forKey: "slotnr_saved_slots")
            ?? defaults.data(forKey: "slotr_saved_slots")
            ?? legacyDefaults.data(forKey: "slotr_saved_slots")
            ?? defaults.data(forKey: "macsnap_saved_slots")
        if let data = savedData,
           let decoded = try? decoder.decode([LayoutSlot].self, from: data) {
            self.slots = decoded.filter { !$0.isEmpty }
            backfillLegacyDisplayMetadata()
            saveSlots()
            return
        }
        
        // 2. Try loading from Application Support file
        do {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                let data = try Data(contentsOf: fileURL)
                let decoded = try decoder.decode([LayoutSlot].self, from: data)
                self.slots = decoded.filter { !$0.isEmpty }
                backfillLegacyDisplayMetadata()
                saveSlots()
                return
            }
        } catch {
            print("Slotnr: Could not load slots from file: \(error)")
        }
        
        self.slots = []
        saveSlots()
    }

    private func backfillLegacyDisplayMetadata() {
        let screens = NSScreen.screens
        let availableDisplays = screens.enumerated().map { index, screen in
            SavedDisplay(
                displayIndex: index,
                name: screen.localizedName,
                width: Double(screen.frame.width),
                height: Double(screen.frame.height)
            )
        }
        let primaryDisplayIndex = NSScreen.main.flatMap { mainScreen in
            screens.firstIndex(where: { $0 == mainScreen })
        }
        slots = Self.backfillLegacyDisplayMetadata(
            slots,
            availableDisplays: availableDisplays,
            primaryDisplayIndex: primaryDisplayIndex
        )
    }

    static func backfillLegacyDisplayMetadata(
        _ slots: [LayoutSlot],
        availableDisplays: [SavedDisplay],
        primaryDisplayIndex: Int?
    ) -> [LayoutSlot] {
        slots.map { slot in
            guard (slot.displays ?? []).isEmpty,
                  let width = slot.screenWidth,
                  let height = slot.screenHeight else {
                return slot
            }
            let matches = availableDisplays.filter {
                Int($0.width.rounded()) == Int(width.rounded())
                    && Int($0.height.rounded()) == Int(height.rounded())
            }
            guard let match = matches.first(where: { $0.displayIndex == primaryDisplayIndex })
                    ?? matches.first else {
                return slot
            }
            var upgraded = slot
            upgraded.displays = [match]
            return upgraded
        }
    }
    
    public func saveSlots() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(slots)
            
            // 1. Always save to UserDefaults (guaranteed to succeed with zero permission issues)
            defaults.set(data, forKey: "slotnr_saved_slots")
            
            // 2. Also try writing to Application Support if available
            try? data.write(to: fileURL, options: .atomic)
        } catch {
            print("Slotnr: Failed to encode slots: \(error)")
        }
    }

    public func exportLayoutData(ids: Set<Int>? = nil) throws -> Data {
        let layouts = slots.filter { slot in
            !slot.isEmpty && (ids == nil || ids?.contains(slot.id) == true)
        }
        guard !layouts.isEmpty else { throw LayoutTransferError.invalidContents }
        let envelope = SlotLayoutExport(layouts: layouts)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(envelope)
    }

    @discardableResult
    public func importLayoutData(_ data: Data) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let envelope = try? decoder.decode(SlotLayoutExport.self, from: data) else {
            if (try? JSONSerialization.jsonObject(with: data)) != nil {
                throw LayoutTransferError.unsupportedFormat
            }
            throw LayoutTransferError.invalidJSON
        }
        guard envelope.format == SlotLayoutExport.format else {
            throw LayoutTransferError.unsupportedFormat
        }
        guard envelope.type == SlotLayoutExport.type else {
            throw LayoutTransferError.unsupportedFormat
        }
        guard envelope.version == SlotLayoutExport.currentVersion else {
            throw LayoutTransferError.unsupportedVersion(envelope.version)
        }
        guard !envelope.layouts.isEmpty,
              envelope.layouts.allSatisfy({ layout in
                  (1...Self.maxSlotCount).contains(layout.id)
                  && !layout.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                  && !layout.windows.isEmpty
                  && layout.windows.allSatisfy { window in
                      window.x.isFinite && window.y.isFinite
                      && window.width.isFinite && window.height.isFinite
                      && window.width > 0 && window.height > 0
                  }
              }),
              Set(envelope.layouts.map(\.id)).count == envelope.layouts.count,
              Set(envelope.layouts.map(\.reorderID)).count == envelope.layouts.count
        else {
            throw LayoutTransferError.invalidContents
        }

        var merged = slots.filter { !$0.isEmpty }
        guard merged.count + envelope.layouts.count <= Self.maxSlotCount else {
            throw LayoutTransferError.slotLimitReached
        }
        var usedIDs = Set(merged.map(\.id))
        for imported in envelope.layouts {
            var layout = imported
            if usedIDs.contains(layout.id) {
                guard let newID = (1...Self.maxSlotCount).first(where: { !usedIDs.contains($0) }) else {
                    throw LayoutTransferError.slotLimitReached
                }
                layout.id = newID
            }
            usedIDs.insert(layout.id)
            layout.reorderID = UUID()
            merged.append(layout)
        }
        slots = merged
        saveSlots()
        return envelope.layouts.count
    }
    
    // MARK: - Slot Actions
    
    public func slot(for id: Int) -> LayoutSlot? {
        slots.first(where: { $0.id == id })
    }

    private func slotDisplayName(for id: Int) -> String {
        slot(for: id)?.displayName
            ?? LocalizationManager.shared.localizedString("slot.defaultNameFormat", default: "Slot %@", id)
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
        renumberSlotsAfterReorder()
        saveSlots()
        return true
    }

    private func renumberSlotsAfterReorder() {
        for index in slots.indices {
            let newID = index + 1
            let oldID = slots[index].id
            if slots[index].name == "Slot \(oldID)" {
                slots[index].name = "Slot \(newID)"
            }
            slots[index].id = newID
        }
    }
    
    @discardableResult
    public func saveCurrentLayout(to slotId: Int) -> Bool {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return false
        }
        
        let capturedWindows = captureOnScreenWindows()
        let message = LocalizationManager.shared.localizedString(
            "slot.toast.saved",
            default: "%@ Saved (%@ Windows)",
            slotDisplayName(for: slotId),
            capturedWindows.count
        )
        return storeWindows(capturedWindows, to: slotId, hudMessage: message)
    }
    
    /// Stores an already-captured window list into a slot.
    /// Shared by the on-screen capture path and the desktop "Slot It" path.
    @discardableResult
    public func storeWindows(_ windows: [SavedWindow], to slotId: Int, hudMessage: String, displays: [SavedDisplay]? = nil) -> Bool {
        guard slotId > 0 else { return false }
        guard !windows.isEmpty else {
            HUDOverlay.shared.show(
                message: LocalizationManager.shared.localizedString("slot.toast.noWindows", default: "No windows to save"),
                icon: "macwindow"
            )
            return false
        }
        let index: Int
        if let existingIndex = slots.firstIndex(where: { $0.id == slotId }) {
            index = existingIndex
        } else {
            guard slotId <= Self.maxSlotCount, slots.count < Self.maxSlotCount else {
                HUDOverlay.shared.show(
                    message: LocalizationManager.shared.localizedString(
                        "slot.toast.maxSlots",
                        default: "You can save up to %@ workspaces",
                        Self.maxSlotCount
                    ),
                    icon: "exclamationmark.triangle"
                )
                return false
            }
            slots.append(LayoutSlot(id: slotId))
            index = slots.count - 1
        }
        
        let savedDisplays = displays ?? displayMetadata(for: windows)
        let screen = NSScreen.main ?? NSScreen.screens.first
        
        slots[index].windows = windows
        slots[index].updatedAt = Date()
        slots[index].displays = savedDisplays
        slots[index].screenWidth = savedDisplays.first?.width ?? screen.map { Double($0.frame.width) } ?? 0
        slots[index].screenHeight = savedDisplays.first?.height ?? screen.map { Double($0.frame.height) } ?? 0
        
        saveSlots()
        
        HUDOverlay.shared.show(message: hudMessage, icon: "tray.and.arrow.down.fill")
        return true
    }
    
    /// Saves a desktop's window list (captured by DesktopManager) into a slot.
    @discardableResult
    public func saveDesktopWindows(_ windows: [SavedWindow], to slotId: Int, desktopLabel: String, display: SavedDisplay? = nil) -> Bool {
        let message = LocalizationManager.shared.localizedString(
            "slot.toast.desktopSaved",
            default: "%@ → %@ (%@ Windows)",
            desktopLabel,
            slotDisplayName(for: slotId),
            windows.count
        )
        return storeWindows(
            windows,
            to: slotId,
            hudMessage: message,
            displays: display.map { [$0] }
        )
    }

    private func displayMetadata(for windows: [SavedWindow]) -> [SavedDisplay] {
        let screens = NSScreen.screens
        var displaysByIndex: [Int: SavedDisplay] = [:]

        for window in windows {
            let frame = CGRect(x: window.x, y: window.y, width: window.width, height: window.height)
            let screen = WindowManager.shared.getScreen(for: frame)
            guard let index = screens.firstIndex(where: { $0 == screen }) else { continue }
            displaysByIndex[index] = SavedDisplay(
                displayIndex: index,
                name: screen.localizedName,
                width: Double(screen.frame.width),
                height: Double(screen.frame.height)
            )
        }

        return displaysByIndex.values.sorted { $0.displayIndex < $1.displayIndex }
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
            HUDOverlay.shared.show(
                message: LocalizationManager.shared.localizedString("slot.toast.empty", default: "%@ is empty", slot.displayName),
                icon: "exclamationmark.triangle"
            )
            return false
        }

        // Ask before anything is closed or moved.
        guard confirmResolutionMismatch(for: slot) else { return false }

        let desktopManager = DesktopManager.shared
        guard let destination = desktopManager.currentDesktopForRecall() else {
            HUDOverlay.shared.show(
                message: LocalizationManager.shared.localizedString("slot.toast.noDesktop", default: "Could not identify the current desktop"),
                icon: "exclamationmark.triangle"
            )
            return false
        }

        let windowsOnOtherDesktops = desktopManager.desktops
            .filter { $0.id != destination.id }
            .flatMap(\.windows)
            .filter { isIncludedInLayout($0, savedWindows: slot.windows) }
        let otherDesktopAction: OtherDesktopAppAction?
        if windowsOnOtherDesktops.isEmpty {
            otherDesktopAction = .closeWindows
        } else {
            guard let action = promptOtherDesktopAppAction(windowsOnOtherDesktops) else { return false }
            otherDesktopAction = action
        }

        var otherDesktopCloseFailureCount = 0
        var appsToReopen = Set<String>()
        var appsToWaitForTermination = Set<String>()
        if !windowsOnOtherDesktops.isEmpty {
            appsToReopen = Set(windowsOnOtherDesktops.map {
                $0.bundleId.isEmpty ? $0.appName : $0.bundleId
            })
            switch otherDesktopAction {
            case .closeWindows:
                let windowManager = WindowManager.shared
                for desktopWindow in windowsOnOtherDesktops {
                    guard let window = windowManager.accessibilityWindow(for: desktopWindow),
                          windowManager.closeWindow(window) else {
                        otherDesktopCloseFailureCount += 1
                        continue
                    }
                }
            case .quitApps:
                _ = quitUnrelatedApps(.quitApps, windows: windowsOnOtherDesktops)
                appsToWaitForTermination = appsToReopen
            case nil:
                return false
            }
        }

        var seenWindowIDs = Set<CGWindowID>()
        let unrelatedWindows = destination.windows.filter {
            !isIncludedInLayout($0, savedWindows: slot.windows)
                && seenWindowIDs.insert($0.id).inserted
        }
        guard let appAction = promptUnrelatedAppAction(unrelatedWindows) else { return false }

        var closeFailureCount = 0
        var stillRunningAppCount = 0
        if appAction == .closeWindows {
            let windowManager = WindowManager.shared
            for desktopWindow in unrelatedWindows {
                guard let window = windowManager.accessibilityWindow(for: desktopWindow),
                      windowManager.closeWindow(window) else {
                    closeFailureCount += 1
                    continue
                }
            }
        } else {
            stillRunningAppCount = quitUnrelatedApps(appAction, windows: unrelatedWindows)
        }

        desktopManager.refresh()
        var startedCount = 0
        var failedCount = 0

        var savedWindowsByApp: [String: [SavedWindow]] = [:]
        var appKeys: [String] = []
        for savedWin in slot.windows {
            let key = savedWin.bundleId.isEmpty ? savedWin.appName : savedWin.bundleId
            if savedWindowsByApp[key] == nil {
                appKeys.append(key)
            }
            savedWindowsByApp[key, default: []].append(savedWin)
        }

        for appKey in appKeys {
            guard let savedWindows = savedWindowsByApp[appKey],
                  let firstSavedWindow = savedWindows.first else {
                continue
            }

            // Reuse the process that owns a matching window on any Space before
            // falling back to app identity. This avoids launching another app
            // instance when its saved window is already open elsewhere.
            let targetApp = runningApplication(
                for: savedWindows,
                representative: firstSavedWindow,
                desktopManager: desktopManager
            )

            if appsToWaitForTermination.contains(appKey),
               !firstSavedWindow.bundleId.isEmpty {
                reopenSavedAppAfterTermination(
                    savedWindows,
                    bundleId: firstSavedWindow.bundleId,
                    appName: firstSavedWindow.appName,
                    onSpace: destination.id,
                    retriesRemaining: 120
                )
                startedCount += savedWindows.count
                continue
            }
            
            // If app isn't running, attempt to launch it if enabled in Settings
            if (targetApp == nil || appsToReopen.contains(appKey)),
               !firstSavedWindow.bundleId.isEmpty,
               AppSettings.shared.autoLaunchClosedApps || appsToReopen.contains(appKey) {
                if let appUrl = NSWorkspace.shared.urlForApplication(withBundleIdentifier: firstSavedWindow.bundleId) {
                    let config = NSWorkspace.OpenConfiguration()
                    config.activates = false
                    NSWorkspace.shared.openApplication(at: appUrl, configuration: config) { app, error in
                        DispatchQueue.main.async {
                            guard let app else {
                                let detail = error?.localizedDescription
                                    ?? LocalizationManager.shared.localizedString("slot.toast.appDidNotLaunch", default: "The application did not launch.")
                                HUDOverlay.shared.show(
                                    message: LocalizationManager.shared.localizedString(
                                        "slot.toast.openFailed",
                                        default: "Could not open %@: %@",
                                        firstSavedWindow.appName,
                                        detail
                                    ),
                                    icon: "exclamationmark.triangle"
                                )
                                return
                            }
                            self.restoreLaunchedAppWindows(
                                savedWindows,
                                in: app,
                                onSpace: destination.id,
                                waitRetriesRemaining: 10
                            )
                        }
                    }
                    startedCount += savedWindows.count
                    continue
                }
            }
            
            if let app = targetApp {
                let restoredCount = restoreWindows(savedWindows, in: app, onSpace: destination.id)
                startedCount += restoredCount
                failedCount += savedWindows.count - restoredCount
            } else {
                failedCount += savedWindows.count
            }
        }
        
        var status = failedCount == 0
            ? LocalizationManager.shared.localizedString(
                "slot.toast.recallStarted",
                default: "%@ Recall Started (%@ Windows)",
                slot.displayName,
                startedCount
            )
            : LocalizationManager.shared.localizedString(
                "slot.toast.recallPartial",
                default: "%@: Started %@ of %@ Windows",
                slot.displayName,
                startedCount,
                slot.windows.count
            )
        var problems: [String] = []
        if closeFailureCount > 0 {
            problems.append(LocalizationManager.shared.localizedString(
                "slot.toast.closeFailures",
                default: "%@ unrelated windows could not be closed",
                closeFailureCount
            ))
        }
        if otherDesktopCloseFailureCount > 0 {
            problems.append(LocalizationManager.shared.localizedString(
                "slot.toast.otherDesktopCloseFailures",
                default: "%@ saved windows could not be closed on other desktops",
                otherDesktopCloseFailureCount
            ))
        }
        if stillRunningAppCount > 0 {
            problems.append(LocalizationManager.shared.localizedString(
                "slot.toast.appsStillRunning",
                default: "%@ unrelated apps are still running",
                stillRunningAppCount
            ))
        }
        if !problems.isEmpty {
            status += " · " + problems.joined(separator: " · ")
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

    private func runningApplication(
        for savedWindows: [SavedWindow],
        representative: SavedWindow,
        desktopManager: DesktopManager
    ) -> NSRunningApplication? {
        let windows = desktopManager.desktops
            .flatMap(\.windows)
            .filter { window in
                if !representative.bundleId.isEmpty {
                    return window.bundleId == representative.bundleId
                }
                return window.appName == representative.appName
            }

        let matchingWindow = windows.min { lhs, rhs in
            func matchesTitle(_ window: DesktopWindow) -> Bool {
                savedWindows.contains {
                    !$0.windowTitle.isEmpty && $0.windowTitle == window.windowName
                }
            }
            let lhsMatchesTitle = matchesTitle(lhs)
            let rhsMatchesTitle = matchesTitle(rhs)
            if lhsMatchesTitle != rhsMatchesTitle {
                return lhsMatchesTitle
            }

            func frameDistance(_ window: DesktopWindow) -> CGFloat {
                savedWindows.map { savedWindow in
                    let frame = CGRect(
                        x: savedWindow.x,
                        y: savedWindow.y,
                        width: savedWindow.width,
                        height: savedWindow.height
                    )
                    return abs(window.frame.minX - frame.minX)
                        + abs(window.frame.minY - frame.minY)
                        + abs(window.frame.width - frame.width)
                        + abs(window.frame.height - frame.height)
                }.min() ?? .greatestFiniteMagnitude
            }
            return frameDistance(lhs) < frameDistance(rhs)
        }

        if let matchingWindow,
           let app = NSRunningApplication(processIdentifier: matchingWindow.ownerPID) {
            return app
        }

        return NSWorkspace.shared.runningApplications.first { app in
            if representative.bundleId.isEmpty {
                return app.localizedName == representative.appName
            }
            return app.bundleIdentifier == representative.bundleId
        }
    }

    private func isIncludedInLayout(_ window: DesktopWindow, savedWindows: [SavedWindow]) -> Bool {
        savedWindows.contains { saved in
            if !saved.bundleId.isEmpty, !window.bundleId.isEmpty {
                return saved.bundleId == window.bundleId
            }
            return saved.appName == window.appName
        }
    }

    private enum UnrelatedAppAction {
        case closeWindows
        case quitApps
        case forceQuitApps
    }

    private enum OtherDesktopAppAction {
        case closeWindows
        case quitApps
    }

    private struct UnrelatedAppEntry {
        var name: String
        var windowCount: Int
    }

    /// Asks how to handle unrelated apps that have windows on the recall
    /// desktop. Returns nil when the user cancels.
    private func promptUnrelatedAppAction(_ windows: [DesktopWindow]) -> UnrelatedAppAction? {
        guard !windows.isEmpty else { return .closeWindows }

        // Group the unrelated windows by their owning app.
        var appsByKey: [String: UnrelatedAppEntry] = [:]
        var appOrder: [String] = []
        for window in windows {
            let key = window.bundleId.isEmpty ? window.appName : window.bundleId
            if appsByKey[key] == nil {
                appOrder.append(key)
                appsByKey[key] = UnrelatedAppEntry(name: window.appName, windowCount: 0)
            }
            appsByKey[key]?.windowCount += 1
        }

        let listedApps = appOrder.prefix(12).map { key in
            let entry = appsByKey[key]!
            return entry.windowCount == 1
                ? LocalizationManager.shared.localizedString("slot.alert.app", default: "• %@", entry.name)
                : LocalizationManager.shared.localizedString("slot.alert.appWithWindows", default: "• %@ (%@ windows)", entry.name, entry.windowCount)
        }
        let remainingApps = appOrder.count - listedApps.count
        let additionalApps = remainingApps > 0
            ? LocalizationManager.shared.localizedString("slot.alert.more", default: "\n• And %@ more", remainingApps)
            : ""

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = LocalizationManager.shared.localizedString("slot.alert.unrelated.title", default: "Unrelated apps are open on this desktop")
        alert.informativeText = LocalizationManager.shared.localizedString(
            "slot.alert.unrelated.instruction",
            default: "%@\n\nChoose what to do with them before recalling the slot.",
            listedApps.joined(separator: "\n") + additionalApps
        )
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("slot.alert.closeRecall", default: "Close Windows & Recall"))
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("slot.alert.quitRecall", default: "Quit Apps & Recall"))
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("slot.alert.forceQuitRecall", default: "Force Quit Apps & Recall"))
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("common.cancel", default: "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .closeWindows
        case .alertSecondButtonReturn: return .quitApps
        case .alertThirdButtonReturn: return .forceQuitApps
        default: return nil
        }
    }

    /// Confirms how to handle saved apps whose windows are on another Space.
    /// Resolutions the slot was saved on that no connected screen has now.
    /// Slots saved without any display information never report a mismatch.
    static func missingResolutions(for slot: LayoutSlot, connected: [CGSize]) -> [CGSize] {
        var saved = (slot.displays ?? []).map { CGSize(width: $0.width, height: $0.height) }
        if saved.isEmpty, let width = slot.screenWidth, let height = slot.screenHeight {
            saved = [CGSize(width: width, height: height)]
        }
        let available = connected.map { CGSize(width: $0.width.rounded(), height: $0.height.rounded()) }
        return saved
            .map { CGSize(width: $0.width.rounded(), height: $0.height.rounded()) }
            .filter { $0.width > 0 && $0.height > 0 && !available.contains($0) }
    }

    private func confirmResolutionMismatch(for slot: LayoutSlot) -> Bool {
        let connected = NSScreen.screens.map(\.frame.size)
        let missing = Self.missingResolutions(for: slot, connected: connected)
        guard !missing.isEmpty else { return true }

        func list(_ sizes: [CGSize]) -> String {
            sizes.map { "\(Int($0.width)) × \(Int($0.height))" }.joined(separator: ", ")
        }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = LocalizationManager.shared.localizedString("slot.alert.resolution.title", default: "Screen resolution doesn’t match")
        alert.informativeText = LocalizationManager.shared.localizedString(
            "slot.alert.resolution.message",
            default: "This layout was saved on %1$@, but your screens are now %2$@. Windows may end up in the wrong place or at the wrong size.",
            list(missing),
            list(connected)
        )
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("slot.alert.resolution.proceed", default: "Recall Anyway"))
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("common.cancel", default: "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func promptOtherDesktopAppAction(_ windows: [DesktopWindow]) -> OtherDesktopAppAction? {
        var appsByKey: [String: UnrelatedAppEntry] = [:]
        var appOrder: [String] = []
        for window in windows {
            let key = window.bundleId.isEmpty ? window.appName : window.bundleId
            if appsByKey[key] == nil {
                appOrder.append(key)
                appsByKey[key] = UnrelatedAppEntry(name: window.appName, windowCount: 0)
            }
            appsByKey[key]?.windowCount += 1
        }

        let listedApps = appOrder.prefix(12).map { key in
            let entry = appsByKey[key]!
            return entry.windowCount == 1
                ? LocalizationManager.shared.localizedString("slot.alert.app", default: "• %@", entry.name)
                : LocalizationManager.shared.localizedString("slot.alert.appWithWindows", default: "• %@ (%@ windows)", entry.name, entry.windowCount)
        }
        let remainingApps = appOrder.count - listedApps.count
        let additionalApps = remainingApps > 0
            ? LocalizationManager.shared.localizedString("slot.alert.more", default: "\n• And %@ more", remainingApps)
            : ""

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = LocalizationManager.shared.localizedString("slot.alert.savedElsewhere.title", default: "Saved apps are open on another desktop")
        alert.informativeText = LocalizationManager.shared.localizedString(
            "slot.alert.savedElsewhere.instruction",
            default: "%@\n\nClose their windows or quit the apps before reopening this slot here.",
            listedApps.joined(separator: "\n") + additionalApps
        )
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("slot.alert.closeRecall", default: "Close Windows & Recall"))
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("slot.alert.quitRecall", default: "Quit Apps & Recall"))
        alert.addButton(withTitle: LocalizationManager.shared.localizedString("common.cancel", default: "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .closeWindows
        case .alertSecondButtonReturn: return .quitApps
        default: return nil
        }
    }

    /// Terminates (gracefully or forcibly) every unrelated app that has
    /// windows on the recall desktop, then waits briefly for them to exit.
    /// Returns how many apps are still running afterwards.
    private func quitUnrelatedApps(_ action: UnrelatedAppAction, windows: [DesktopWindow]) -> Int {
        var pids: Set<pid_t> = []
        for window in windows {
            guard NSRunningApplication(processIdentifier: window.ownerPID) != nil else { continue }
            pids.insert(window.ownerPID)
        }

        for pid in pids {
            guard let app = NSRunningApplication(processIdentifier: pid) else { continue }
            switch action {
            case .forceQuitApps:
                app.forceTerminate()
            case .quitApps:
                app.terminate()
            case .closeWindows:
                break
            }
        }

        // Give apps a moment to exit, keeping the main run loop responsive.
        let deadline = Date().addingTimeInterval(2.0)
        while Date() < deadline {
            guard pids.contains(where: { NSRunningApplication(processIdentifier: $0) != nil }) else { break }
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.1))
        }

        return pids.filter { NSRunningApplication(processIdentifier: $0) != nil }.count
    }

    private func reopenSavedAppAfterTermination(
        _ savedWindows: [SavedWindow],
        bundleId: String,
        appName: String,
        onSpace spaceID: Int64,
        retriesRemaining: Int
    ) {
        if NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == bundleId }) {
            guard retriesRemaining > 0 else {
                HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.appStillQuitting", default: "%@ is still quitting; could not reopen it", appName), icon: "exclamationmark.triangle")
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.reopenSavedAppAfterTermination(
                    savedWindows,
                    bundleId: bundleId,
                    appName: appName,
                    onSpace: spaceID,
                    retriesRemaining: retriesRemaining - 1
                )
            }
            return
        }

        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.appNotFound", default: "Could not find %@ to reopen", appName), icon: "exclamationmark.triangle")
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { app, error in
            DispatchQueue.main.async {
                guard let app else {
                    let detail = error?.localizedDescription ?? LocalizationManager.shared.localizedString("slot.toast.appDidNotLaunch", default: "The application did not launch.")
                    HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.openFailed", default: "Could not open %@: %@", appName, detail), icon: "exclamationmark.triangle")
                    return
                }
                self.restoreLaunchedAppWindows(
                    savedWindows,
                    in: app,
                    onSpace: spaceID,
                    waitRetriesRemaining: 60
                )
            }
        }
    }

    private func restoreWindows(_ savedWindows: [SavedWindow], in app: NSRunningApplication, onSpace spaceID: Int64) -> Int {
        let pid = app.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)
        
        var windowsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
              let windowList = windowsRef as? [AXUIElement], !windowList.isEmpty else {
            return 0
        }

        var availableWindows = windowList
        var restoredCount = 0
        for savedWin in savedWindows {
            let frame = CGRect(x: savedWin.x, y: savedWin.y, width: savedWin.width, height: savedWin.height)
            let titleMatches = savedWin.windowTitle.isEmpty
                ? []
                : availableWindows.indices.filter {
                    WindowManager.shared.getWindowTitle(availableWindows[$0]) == savedWin.windowTitle
                }
            let candidateIndices = titleMatches.isEmpty ? Array(availableWindows.indices) : titleMatches
            guard let targetIndex = candidateIndices.min(by: { lhs, rhs in
                let lhsDistance = frameDistance(of: availableWindows[lhs], from: frame)
                let rhsDistance = frameDistance(of: availableWindows[rhs], from: frame)
                if lhsDistance == rhsDistance {
                    return abs(lhs - savedWin.windowIndex) < abs(rhs - savedWin.windowIndex)
                }
                return lhsDistance < rhsDistance
            }) else {
                continue
            }
            let targetWin = availableWindows.remove(at: targetIndex)
            if restoreWindow(savedWin, in: app, accessibilityWindow: targetWin, onSpace: spaceID) {
                restoredCount += 1
            }
        }
        return restoredCount
    }

    /// A freshly launched app takes a moment to create its windows; wait for
    /// it to open at least as many windows as the slot saved (bounded), then
    /// restore them to their saved frames.
    private func restoreLaunchedAppWindows(
        _ savedWindows: [SavedWindow],
        in app: NSRunningApplication,
        onSpace spaceID: Int64,
        waitRetriesRemaining: Int
    ) {
        let desktopManager = DesktopManager.shared
        desktopManager.refresh()

        guard windowCount(forPID: app.processIdentifier) < savedWindows.count, waitRetriesRemaining > 0 else {
            let restoredCount = self.restoreWindows(savedWindows, in: app, onSpace: spaceID)
            if restoredCount < savedWindows.count {
                let appName = app.localizedName ?? LocalizationManager.shared.localizedString("slot.toast.theApp", default: "the app")
                HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.restoreAllWindows", default: "Could not restore all %@'s windows", appName), icon: "exclamationmark.triangle")
            }
            desktopManager.refresh()
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.restoreLaunchedAppWindows(
                savedWindows,
                in: app,
                onSpace: spaceID,
                waitRetriesRemaining: waitRetriesRemaining - 1
            )
        }
    }

    private func windowCount(forPID pid: pid_t) -> Int {
        let appElement = AXUIElementCreateApplication(pid)
        var windowsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
              let windows = windowsRef as? [AXUIElement] else {
            return 0
        }
        return windows.count
    }

    private func restoreWindow(
        _ savedWin: SavedWindow,
        in app: NSRunningApplication,
        accessibilityWindow targetWin: AXUIElement,
        onSpace spaceID: Int64
    ) -> Bool {
        let frame = CGRect(x: savedWin.x, y: savedWin.y, width: savedWin.width, height: savedWin.height)

        // A hidden (⌘H) app keeps its windows off screen even once unminimized.
        let wasHidden = app.isHidden
        if wasHidden {
            app.unhide()
        }

        var isMinRef: CFTypeRef?
        let wasMinimized = AXUIElementCopyAttributeValue(targetWin, kAXMinimizedAttribute as CFString, &isMinRef) == .success
            && (isMinRef as? Bool) == true
        if wasMinimized {
            AXUIElementSetAttributeValue(targetWin, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }

        // Wait out the Dock animation: until the window is back on screen, the
        // lookup can match another window of the same app and resizing is ignored.
        DispatchQueue.main.asyncAfter(deadline: .now() + (wasMinimized || wasHidden ? 0.6 : 0)) {
            if wasMinimized || wasHidden {
                AXUIElementPerformAction(targetWin, kAXRaiseAction as CFString)
            }
            // The window may live on another desktop or not be listed yet, so
            // locate it with retries before moving it to the recall desktop.
            self.locateAndMoveWindow(
                savedWin,
                in: app,
                accessibilityWindow: targetWin,
                frame: frame,
                toSpaceID: spaceID,
                lookupRetriesRemaining: 8
            )
        }
        return true
    }

    /// Finds the window's server-side id (retrying while it becomes visible)
    /// and moves it to the recall desktop, then restores its saved frame.
    private func locateAndMoveWindow(
        _ savedWin: SavedWindow,
        in app: NSRunningApplication,
        accessibilityWindow targetWin: AXUIElement,
        frame: CGRect,
        toSpaceID spaceID: Int64,
        lookupRetriesRemaining: Int
    ) {
        let desktopManager = DesktopManager.shared
        desktopManager.refresh()

        guard let windowID = desktopManager.windowID(for: app, accessibilityWindow: targetWin) else {
            guard lookupRetriesRemaining > 0 else {
                HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.windowNotFound", default: "Could not find %@'s window to restore", savedWin.appName), icon: "exclamationmark.triangle")
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                self.locateAndMoveWindow(
                    savedWin,
                    in: app,
                    accessibilityWindow: targetWin,
                    frame: frame,
                    toSpaceID: spaceID,
                    lookupRetriesRemaining: lookupRetriesRemaining - 1
                )
            }
            return
        }

        guard desktopManager.moveWindow(windowID, toSpaceID: spaceID) else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.moveToDesktop", default: "Could not move %@ to the current desktop", savedWin.appName), icon: "exclamationmark.triangle")
            return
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
                HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.moveToDesktop", default: "Could not move %@ to the current desktop", appName), icon: "exclamationmark.triangle")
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
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.restorePositionSize", default: "Could not restore %@'s window position or size", appName), icon: "exclamationmark.triangle")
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
        let displayName = slots[index].displayName
        slots.remove(at: index)
        if editingSlotId == slotId {
            cancelEditing()
        }
        saveSlots()
        HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("slot.toast.removed", default: "Removed %@", displayName), icon: "trash")
    }

    public func clearAllSlots() {
        guard !slots.isEmpty else {
            cancelEditing()
            return
        }
        slots.removeAll()
        cancelEditing()
        saveSlots()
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
