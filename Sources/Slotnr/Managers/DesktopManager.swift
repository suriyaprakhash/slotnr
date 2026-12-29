import AppKit
import UniformTypeIdentifiers

// MARK: - Screen Orientation

public enum ScreenOrientation: String, Equatable {
    case landscape
    case portrait
    case square
    
    public var label: String {
        switch self {
        case .landscape: return LocalizationManager.shared.localizedString("orientation.landscape", default: "Landscape")
        case .portrait: return LocalizationManager.shared.localizedString("orientation.portrait", default: "Portrait")
        case .square: return LocalizationManager.shared.localizedString("orientation.square", default: "Square")
        }
    }
    
    public var iconName: String {
        switch self {
        case .landscape: return "rectangle"
        case .portrait: return "rectangle.portrait"
        case .square: return "square"
        }
    }
    
    public static func from(frame: CGRect) -> ScreenOrientation {
        guard frame.width > 0, frame.height > 0 else { return .landscape }
        if abs(frame.width - frame.height) < 1 { return .square }
        return frame.width > frame.height ? .landscape : .portrait
    }
}

// MARK: - Desktop Window

public struct DesktopWindow: Identifiable, Hashable {
    public let id: CGWindowID
    public let spaceID: Int64
    public let ownerPID: pid_t
    public let appName: String
    public let bundleId: String
    public let windowName: String
    public let frame: CGRect
    /// Ordinal window index within its app on this desktop (used on restore).
    public let windowIndex: Int
    
    public init(id: CGWindowID, spaceID: Int64, ownerPID: pid_t, appName: String, bundleId: String, windowName: String, frame: CGRect, windowIndex: Int) {
        self.id = id
        self.spaceID = spaceID
        self.ownerPID = ownerPID
        self.appName = appName
        self.bundleId = bundleId
        self.windowName = windowName
        self.frame = frame
        self.windowIndex = windowIndex
    }
}

// MARK: - Desktop Info

public struct DesktopInfo: Identifiable, Equatable {
    /// SLS space id — stable and unique across displays.
    public let id: Int64
    /// 0-based position in Mission Control order (across all displays).
    public let index: Int
    public let displayIndex: Int
    public let monitorName: String
    public let isCurrent: Bool
    public let isMultiDisplay: Bool
    public let orientation: ScreenOrientation
    public let displayBounds: CGRect
    public let hasFinderDesktopSurface: Bool
    public let windows: [DesktopWindow]
    
    public init(id: Int64, index: Int, displayIndex: Int, monitorName: String = "", isCurrent: Bool, isMultiDisplay: Bool, orientation: ScreenOrientation, displayBounds: CGRect = .zero, hasFinderDesktopSurface: Bool = false, windows: [DesktopWindow]) {
        self.id = id
        self.index = index
        self.displayIndex = displayIndex
        self.monitorName = monitorName
        self.isCurrent = isCurrent
        self.isMultiDisplay = isMultiDisplay
        self.orientation = orientation
        self.displayBounds = displayBounds
        self.hasFinderDesktopSurface = hasFinderDesktopSurface
        self.windows = windows
    }
    
    public var displayName: String {
        let displayLabel = monitorName.isEmpty ? "Display \(displayIndex + 1)" : "\(monitorName) · Display \(displayIndex + 1)"
        return "\(displayLabel) — Desktop \(index + 1)"
    }
    
    public var localizedDisplayName: String {
        let manager = LocalizationManager.shared
        if monitorName.isEmpty {
            return manager.localizedString("desktop.displayNameFormat", default: "Display %@ — Desktop %@", displayIndex + 1, index + 1)
        }
        return manager.localizedString("desktop.monitorDisplayNameFormat", default: "%@ · Display %@ — Desktop %@", monitorName, displayIndex + 1, index + 1)
    }

    public var isEmpty: Bool {
        windows.isEmpty
    }
    
    /// One representative window per app, deduped by bundle id, in display order.
    public var uniqueApps: [DesktopWindow] {
        var seen = Set<String>()
        return windows.filter {
            let key = $0.bundleId.isEmpty ? $0.appName : $0.bundleId
            return seen.insert(key).inserted
        }
    }
}

// MARK: - Desktop Manager

/// Enumerates the current macOS Spaces (desktops) and the app windows running
/// on each one, using the SkyLight (SLS) private APIs plus the public
/// CGWindowList APIs. This is the same family of APIs Hammerspoon's
/// `hs.spaces` uses; the symbols are resolved with dlsym so the app never
/// links against the private framework directly.
public class DesktopManager: ObservableObject {
    public static let shared = DesktopManager()
    
    @Published public private(set) var desktops: [DesktopInfo] = []
    @Published public private(set) var isAvailable: Bool = false
    
    private var pollTimer: Timer?
    private var refreshCycle: Int = 0
    private var desktopSwitchQueue: [UInt16] = []
    private var queuedDesktopSwitchIDs: [Int64] = []
    private var desktopSwitchInProgress = false
    private var pendingDesktopSwitchID: Int64?
    private var desktopSwitchGeneration = 0
    private var displayUUIDByIndex: [Int: String] = [:]
    private var windowDetailCache: [CGWindowID: WindowDetail] = [:]
    private var iconCache: [String: NSImage] = [:]
    
    private let skyLightHandle: UnsafeMutableRawPointer?
    private let slsMainConnectionID: SLSMainConnectionIDFn?
    private let slsCopyManagedDisplaySpaces: SLSCopyManagedDisplaySpacesFn?
    private let slsManagedDisplayGetCurrentSpace: SLSManagedDisplayGetCurrentSpaceFn?
    private let slsManagedDisplaySetCurrentSpace: SLSManagedDisplaySetCurrentSpaceFn?
    private let slsCopyWindowsWithOptionsAndTags: SLSCopyWindowsWithOptionsAndTagsFn?
    private let slsMoveWindowsToManagedSpace: SLSMoveWindowsToManagedSpaceFn?
    
    /// Window server-side details, cached per CGWindowID. Window numbers are
    /// stable, so steady-state refreshes make zero extra WindowServer calls
    /// for windows on inactive spaces.
    private struct WindowDetail {
        let ownerPID: pid_t
        let appName: String
        let bundleId: String
        let windowName: String
        let frame: CGRect
        let layer: Int
        let alpha: Double
    }
    
    private static let skippedOwners: Set<String> = [
        "Dock", "WindowServer", "NotificationCenter", "ControlCenter"
    ]
    
    private init() {
        let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
        skyLightHandle = handle
        slsMainConnectionID = Self.resolve(handle, "SLSMainConnectionID")
        slsCopyManagedDisplaySpaces = Self.resolve(handle, "SLSCopyManagedDisplaySpaces")
        slsManagedDisplayGetCurrentSpace = Self.resolve(handle, "SLSManagedDisplayGetCurrentSpace")
        slsManagedDisplaySetCurrentSpace = Self.resolve(handle, "SLSManagedDisplaySetCurrentSpace")
        slsCopyWindowsWithOptionsAndTags = Self.resolve(handle, "SLSCopyWindowsWithOptionsAndTags")
        slsMoveWindowsToManagedSpace = Self.resolve(handle, "SLSMoveWindowsToManagedSpace")
        
        startPolling()
    }
    
    deinit {
        stopPolling()
    }
    
    private static func resolve<T>(_ handle: UnsafeMutableRawPointer?, _ name: String) -> T? {
        guard let handle, let symbol = dlsym(handle, name) else { return nil }
        return unsafeBitCast(symbol, to: T.self)
    }
    
    // MARK: - Polling
    
    private func startPolling() {
        guard pollTimer == nil else { return }
        
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.refreshInternal()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
        
        // Re-check promptly when a display is added, removed, or reconfigured.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshInternal()
        }
        
        // Re-check immediately on Space switches or app activation.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshInternal()
        }
        
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshInternal()
        }
        
        refreshInternal()
    }
    
    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }
    
    public func refresh() {
        refreshInternal()
    }

    public func currentDesktopForRecall() -> DesktopInfo? {
        refreshInternal()
        return preferredCurrentDesktop()
    }

    /// The current desktop on the display the user is working on.
    ///
    /// On multi-display systems, taking the first current desktop in list order
    /// always picks the first display's desktop, which is not necessarily the
    /// display the user switched spaces on. Resolve against the display under
    /// the pointer (falling back to the main window's display, then the
    /// primary display) and match by screen bounds.
    public func preferredCurrentDesktop() -> DesktopInfo? {
        let current = desktops.filter { $0.isCurrent }
        guard let first = current.first else { return nil }
        guard current.count > 1 else { return first }

        let pointerLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(pointerLocation) })
            ?? AppDelegate.shared?.mainWindow?.screen
            ?? NSScreen.main
        guard let screen, let primary = NSScreen.screens.first else { return first }

        let screenBounds = CGRect(
            x: screen.frame.origin.x,
            y: primary.frame.height - screen.frame.maxY,
            width: screen.frame.width,
            height: screen.frame.height
        )
        return current.first(where: { $0.displayBounds == screenBounds })
            ?? current.first(where: { $0.displayBounds.intersects(screenBounds) })
            ?? first
    }

    public func windowID(for app: NSRunningApplication, accessibilityWindow: AXUIElement) -> CGWindowID? {
        let frame = WindowManager.shared.getWindowFrame(accessibilityWindow)
        let title = WindowManager.shared.getWindowTitle(accessibilityWindow)
        let appWindows = desktops
            .flatMap(\.windows)
            .reduce(into: [CGWindowID: DesktopWindow]()) { uniqueWindows, window in
                guard window.ownerPID == app.processIdentifier else { return }
                uniqueWindows[window.id] = window
            }
            .values
        guard !appWindows.isEmpty else { return nil }

        let titleMatches = appWindows.filter { title.isEmpty || $0.windowName == title }
        let candidates = titleMatches.isEmpty ? Array(appWindows) : titleMatches
        if let frame {
            return candidates.min { frameDistance($0.frame, frame) < frameDistance($1.frame, frame) }?.id
        }
        return candidates.count == 1 ? candidates.first?.id : nil
    }

    public func moveWindow(_ windowID: CGWindowID, toSpaceID spaceID: Int64) -> Bool {
        if desktops.first(where: { $0.id == spaceID })?.windows.contains(where: { $0.id == windowID }) == true {
            return true
        }
        guard let mainConnectionID = slsMainConnectionID,
              let moveWindows = slsMoveWindowsToManagedSpace else {
            return false
        }

        let windowIDs = [NSNumber(value: windowID)] as CFArray
        moveWindows(mainConnectionID(), windowIDs, UInt64(bitPattern: spaceID))
        return true
    }

    public func window(_ windowID: CGWindowID, isOnSpaceID spaceID: Int64) -> Bool {
        desktops.first(where: { $0.id == spaceID })?.windows.contains(where: { $0.id == windowID }) == true
    }

    public func windowIsOnCurrentSpace(_ windowID: CGWindowID) -> Bool {
        desktops.contains { desktop in
            desktop.isCurrent && desktop.windows.contains { $0.id == windowID }
        }
    }

    private func frameDistance(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
        abs(lhs.minX - rhs.minX)
            + abs(lhs.minY - rhs.minY)
            + abs(lhs.width - rhs.width)
            + abs(lhs.height - rhs.height)
    }
    
    // MARK: - Refresh
    
    private func refreshInternal() {
        guard let mainConnectionID = slsMainConnectionID,
              let copyDisplaySpaces = slsCopyManagedDisplaySpaces,
              let copySpaceWindows = slsCopyWindowsWithOptionsAndTags else {
            isAvailable = false
            return
        }
        
        let connectionID = mainConnectionID()
        guard let unmanagedDisplays = copyDisplaySpaces(connectionID) else {
            // Transient failures keep the last known state when we have some.
            if desktops.isEmpty { isAvailable = false }
            return
        }
        let displays = (unmanagedDisplays.takeRetainedValue() as NSArray) as? [[String: Any]] ?? []
        guard !displays.isEmpty else {
            if desktops.isEmpty { isAvailable = false }
            return
        }
        
        isAvailable = true
        
        // 1. Collect user + fullscreen spaces, keeping Mission Control order.
        struct SpaceEntry {
            let spaceID: Int64
            let displayIndex: Int
            let isCurrent: Bool
        }
        var entries: [SpaceEntry] = []
        for (displayIndex, display) in displays.enumerated() {
            // macOS returns "Current Space" as a dict containing id64 / ManagedSpaceID (older versions may use NSNumber).
            let currentSpaceDict = display["Current Space"] as? [String: Any]
            let currentSpaceIDFromDictionary = (currentSpaceDict?["id64"] as? NSNumber)?.int64Value
                ?? (currentSpaceDict?["ManagedSpaceID"] as? NSNumber)?.int64Value
                ?? (display["Current Space"] as? NSNumber)?.int64Value
            let currentSpaceIDFromSkyLight: Int64? = {
                guard let displayUUID = display["Display Identifier"] as? String,
                      let getCurrentSpace = slsManagedDisplayGetCurrentSpace else { return nil }
                let spaceID = getCurrentSpace(connectionID, displayUUID as CFString)
                return spaceID == 0 ? nil : Int64(bitPattern: spaceID)
            }()
            let currentSpaceID = currentSpaceIDFromSkyLight ?? currentSpaceIDFromDictionary
            let spaces = display["Spaces"] as? [[String: Any]] ?? []
            for space in spaces {
                guard let spaceID = (space["id64"] as? NSNumber)?.int64Value
                    ?? (space["ManagedSpaceID"] as? NSNumber)?.int64Value else { continue }
                let spaceType = (space["type"] as? NSNumber)?.intValue ?? 0
                // 0 = user desktop, 4 = fullscreen app space; skip the rest.
                guard spaceType == 0 || spaceType == 4 else { continue }
                
                let isCurrent: Bool
                if let currentSpaceID {
                    isCurrent = (spaceID == currentSpaceID)
                } else {
                    // Older macOS: per-space boolean flags.
                    isCurrent = (space["current"] as? Bool) ?? (space["active"] as? Bool) ?? false
                }
                entries.append(SpaceEntry(spaceID: spaceID, displayIndex: displayIndex, isCurrent: isCurrent))
            }
        }
        
        // 2. Window ids per space (option 0x2 = exclude minimized windows).
        var spaceWindows: [Int64: [CGWindowID]] = [:]
        var allWindowIDs: Set<CGWindowID> = []
        for entry in entries {
            var setTags: UInt64 = 0
            var clearTags: UInt64 = 0
            let spaceIDs = [NSNumber(value: entry.spaceID)] as CFArray
            if let unmanaged = copySpaceWindows(connectionID, 0, spaceIDs, 0x2, &setTags, &clearTags) {
                let ids = (unmanaged.takeRetainedValue() as NSArray) as? [NSNumber] ?? []
                let cgsIDs = ids.map { $0.uint32Value }
                spaceWindows[entry.spaceID] = cgsIDs
                allWindowIDs.formUnion(cgsIDs)
            } else {
                spaceWindows[entry.spaceID] = []
            }
        }
        
        // 3. Window details. Active-space windows are re-fetched every poll so
        //    moving/resizing windows stays accurate. Inactive-space windows are
        //    cache-backed to keep the poll cheap, but the cache goes stale when
        //    a window is dragged to another space or a display is reconfigured,
        //    so re-fetch them every few cycles to keep other-desktop previews
        //    showing the right position and size.
        refreshCycle &+= 1
        var currentSpaceWindowIDs: Set<CGWindowID> = []
        for entry in entries where entry.isCurrent {
            currentSpaceWindowIDs.formUnion(spaceWindows[entry.spaceID] ?? [])
        }
        let alwaysRefresh: Set<CGWindowID> = refreshCycle % 4 == 0
            ? allWindowIDs
            : currentSpaceWindowIDs
        refreshWindowDetails(for: allWindowIDs, alwaysRefresh: alwaysRefresh)
        
        // 4. Orientation & Quartz bounds per display.
        var orientationByDisplay: [Int: ScreenOrientation] = [:]
        var boundsByDisplay: [Int: CGRect] = [:]
        var monitorNameByDisplay: [Int: String] = [:]
        var currentDisplayUUIDByIndex: [Int: String] = [:]
        for (displayIndex, display) in displays.enumerated() {
            let targetScreen = screen(forDisplay: display, displayIndex: displayIndex)
            monitorNameByDisplay[displayIndex] = targetScreen?.localizedName ?? ""
            if let displayUUID = display["Display Identifier"] as? String
                ?? display["DisplayUUID"] as? String
                ?? targetScreen.flatMap(Self.screenUUIDString) {
                currentDisplayUUIDByIndex[displayIndex] = displayUUID
            }
            let bounds = quartzBounds(forDisplay: display, displayIndex: displayIndex)
            boundsByDisplay[displayIndex] = bounds
            orientationByDisplay[displayIndex] = .from(frame: bounds)
        }
        displayUUIDByIndex = currentDisplayUUIDByIndex
        
        // 5. Build the desktop models.
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let isMultiDisplay = displays.count > 1
        let newDesktops: [DesktopInfo] = entries.enumerated().map { (ordinal, entry) in
            var indexPerApp: [String: Int] = [:]
            var windows: [DesktopWindow] = []
            var hasFinderDesktopSurface = false
            for windowID in (spaceWindows[entry.spaceID] ?? []) {
                guard let detail = windowDetailCache[windowID] else { continue }
                // Regular app windows only: layer 0, visible, real apps.
                guard detail.layer == 0, detail.alpha > 0.5 else { continue }
                guard detail.ownerPID != selfPID else { continue }
                guard !DesktopManager.skippedOwners.contains(detail.appName) else { continue }
                guard detail.frame.width >= 60, detail.frame.height >= 60 else { continue }
                if isFinderDesktopSurface(detail, displayBounds: boundsByDisplay[entry.displayIndex] ?? .zero) {
                    hasFinderDesktopSurface = true
                    continue
                }
                
                let appKey = detail.bundleId.isEmpty ? detail.appName : detail.bundleId
                let windowIndex = indexPerApp[appKey] ?? 0
                indexPerApp[appKey] = windowIndex + 1
                
                windows.append(DesktopWindow(
                    id: windowID,
                    spaceID: entry.spaceID,
                    ownerPID: detail.ownerPID,
                    appName: detail.appName,
                    bundleId: detail.bundleId,
                    windowName: detail.windowName,
                    frame: detail.frame,
                    windowIndex: windowIndex
                ))
            }
            
            return DesktopInfo(
                id: entry.spaceID,
                index: ordinal,
                displayIndex: entry.displayIndex,
                monitorName: monitorNameByDisplay[entry.displayIndex] ?? "",
                isCurrent: entry.isCurrent,
                isMultiDisplay: isMultiDisplay,
                orientation: orientationByDisplay[entry.displayIndex] ?? .landscape,
                displayBounds: boundsByDisplay[entry.displayIndex] ?? .zero,
                hasFinderDesktopSurface: hasFinderDesktopSurface,
                windows: windows
            )
        }
        
        // Only publish on real changes to avoid needless SwiftUI updates.
        if newDesktops != desktops {
            desktops = newDesktops
        }
    }
    
    private func refreshWindowDetails(for windowIDs: Set<CGWindowID>, alwaysRefresh: Set<CGWindowID>) {
        for windowID in windowIDs where alwaysRefresh.contains(windowID) || windowDetailCache[windowID] == nil {
            if let detail = windowDetail(for: windowID) {
                windowDetailCache[windowID] = detail
            }
        }
        // Drop details for windows that no longer exist.
        windowDetailCache = windowDetailCache.filter { windowIDs.contains($0.key) }
    }
    
    private func windowDetail(for windowID: CGWindowID) -> WindowDetail? {
        guard let info = CGWindowListCopyWindowInfo([.optionIncludingWindow], windowID) as? [[String: Any]],
              let window = info.first else {
            return nil
        }
        let appName = window[kCGWindowOwnerName as String] as? String ?? ""
        let ownerPID = (window[kCGWindowOwnerPID as String] as? NSNumber)?.intValue ?? 0
        let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue ?? -99
        let alpha = (window[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1.0
        let windowName = window[kCGWindowName as String] as? String ?? ""
        let bundleId: String = {
            guard ownerPID > 0 else { return "" }
            return NSRunningApplication(processIdentifier: Int32(ownerPID))?.bundleIdentifier ?? ""
        }()
        
        var frame = CGRect.zero
        if let bounds = window[kCGWindowBounds as String] as? [String: Any] {
            frame = CGRect(
                x: bounds["X"] as? Double ?? 0,
                y: bounds["Y"] as? Double ?? 0,
                width: bounds["Width"] as? Double ?? 0,
                height: bounds["Height"] as? Double ?? 0
            )
        }

        return WindowDetail(
            ownerPID: pid_t(ownerPID),
            appName: appName,
            bundleId: bundleId,
            windowName: windowName,
            frame: frame,
            layer: layer,
            alpha: alpha
        )
    }

    private func isFinderDesktopSurface(_ detail: WindowDetail, displayBounds: CGRect) -> Bool {
        guard detail.appName == "Finder",
              detail.windowName.isEmpty,
              displayBounds.width > 100,
              displayBounds.height > 100 else {
            return false
        }
        let visibleArea = detail.frame.intersection(displayBounds)
        return visibleArea.width >= displayBounds.width * 0.9
            && visibleArea.height >= displayBounds.height * 0.9
    }
    
    // MARK: - Display Geometry & Orientation
    
    private func screen(forDisplay display: [String: Any], displayIndex: Int) -> NSScreen? {
        if let displayUUID = display["Display Identifier"] as? String ?? display["DisplayUUID"] as? String,
           let matched = NSScreen.screens.first(where: {
               Self.screenUUIDString($0)?.caseInsensitiveCompare(displayUUID) == .orderedSame
           }) {
            return matched
        }
        return displayIndex < NSScreen.screens.count ? NSScreen.screens[displayIndex] : NSScreen.main
    }
    
    private func quartzBounds(forDisplay display: [String: Any], displayIndex: Int) -> CGRect {
        guard let targetScreen = screen(forDisplay: display, displayIndex: displayIndex) else {
            return .zero
        }
        guard let primary = NSScreen.screens.first else {
            return targetScreen.frame
        }
        let primaryHeight = primary.frame.height
        let qX = targetScreen.frame.origin.x
        let qY = primaryHeight - (targetScreen.frame.origin.y + targetScreen.frame.height)
        return CGRect(x: qX, y: qY, width: targetScreen.frame.width, height: targetScreen.frame.height)
    }
    
    private static func screenUUIDString(_ screen: NSScreen) -> String? {
        if let screenNumber = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value,
           let uuid = CGDisplayCreateUUIDFromDisplayID(screenNumber)?.takeRetainedValue(),
           let uuidString = CFUUIDCreateString(nil, uuid) as String? {
            return uuidString
        }
        let key = NSDeviceDescriptionKey("NSScreenDeviceUUIDKey")
        if let string = screen.deviceDescription[key] as? String {
            return string
        }
        guard let data = screen.deviceDescription[key] as? Data, data.count == 16 else {
            return nil
        }
        let bytes = [UInt8](data)
        func hex(_ offset: Int, _ count: Int) -> String {
            bytes[offset..<(offset + count)].map { String(format: "%02x", $0) }.joined()
        }
        return "\(hex(0, 8))-\(hex(8, 4))-\(hex(12, 4))-\(hex(16, 4))-\(hex(20, 12))"
    }
    
    // MARK: - App Icons
    
    /// Cached app icon for the app that owns a window.
    public func icon(for window: DesktopWindow) -> NSImage {
        let key = window.bundleId.isEmpty ? window.appName : window.bundleId
        if let cached = iconCache[key] { return cached }
        
        let image: NSImage
        if !window.bundleId.isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: window.bundleId) {
            image = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            image = NSWorkspace.shared.icon(for: UTType.application)
        }
        iconCache[key] = image
        return image
    }
    
    // MARK: - Slot It
    
    /// Saves this desktop's window layout as a new workspace.
    public func slotIt(_ desktop: DesktopInfo) {
        guard !desktop.isEmpty else { return }
        
        guard let slotId = SlotManager.shared.nextSlotID() else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.cannotCreateWorkspace", default: "Unable to create another workspace"), icon: "exclamationmark.triangle")
            return
        }
        
        saveDesktop(desktop, toSlotId: slotId)
    }
    
    /// Saves a desktop's window layout into a specific workspace.
    public func saveDesktop(_ desktop: DesktopInfo, toSlotId slotId: Int) {
        refreshInternal()
        let desktopToSave = desktops.first(where: { $0.id == desktop.id }) ?? desktop
        guard !desktopToSave.isEmpty else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.desktopNoWindows", default: "%@ Has No Windows", desktopToSave.localizedDisplayName), icon: "macwindow")
            return
        }
        
        let savedWindows: [SavedWindow] = desktopToSave.windows.map { window in
            let accessibilityFrame = desktopToSave.isCurrent
                ? WindowManager.shared.accessibilityWindow(for: window).flatMap(WindowManager.shared.getWindowFrame)
                : nil
            let frame = accessibilityFrame ?? window.frame
            return SavedWindow(
                bundleId: window.bundleId,
                appName: window.appName,
                windowTitle: window.windowName,
                x: Double(frame.origin.x),
                y: Double(frame.origin.y),
                width: Double(frame.width),
                height: Double(frame.height),
                windowIndex: window.windowIndex
            )
        }
        let display = SavedDisplay(
            displayIndex: desktopToSave.displayIndex,
            name: desktopToSave.monitorName,
            width: Double(desktopToSave.displayBounds.width),
            height: Double(desktopToSave.displayBounds.height)
        )
        SlotManager.shared.saveDesktopWindows(
            savedWindows,
            to: slotId,
            desktopLabel: desktopToSave.localizedDisplayName,
            display: display
        )
    }
    
    /// Targets an external application window for Quick Snap when clicked in the Film Roll.
    public func selectTargetWindow(_ window: DesktopWindow) {
        WindowManager.shared.selectTargetWindow(window)
    }
    
    // MARK: - Switch Desktop (Space)
    
    /// Switches to the given desktop by simulating Control+Left/Right.
    public func switchToDesktop(_ desktop: DesktopInfo) {
        guard pendingDesktopSwitchID != desktop.id else { return }
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.allowAccessibilitySwitch", default: "Allow Accessibility access to switch desktops"), icon: "exclamationmark.triangle")
            return
        }

        let displaySpaces = desktops.filter { $0.displayIndex == desktop.displayIndex }
        guard let targetPosition = displaySpaces.firstIndex(where: { $0.id == desktop.id }),
              let currentDesktop = displaySpaces.first(where: { $0.isCurrent }) else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.cannotDetermineDesktop", default: "Cannot determine the current desktop"), icon: "exclamationmark.triangle")
            return
        }

        let originDesktop = pendingDesktopSwitchID.flatMap { id in
            displaySpaces.first(where: { $0.id == id })
        } ?? currentDesktop
        guard let originPosition = displaySpaces.firstIndex(where: { $0.id == originDesktop.id }) else { return }
        let distance = targetPosition - originPosition
        guard distance != 0 else { return }

        if let setCurrentSpace = slsManagedDisplaySetCurrentSpace,
           let displayUUID = displayUUIDByIndex[desktop.displayIndex],
           let connectionID = slsMainConnectionID?() {
            if desktopSwitchInProgress {
                if queuedDesktopSwitchIDs.last != desktop.id {
                    queuedDesktopSwitchIDs.append(desktop.id)
                }
                return
            }

            pendingDesktopSwitchID = desktop.id
            desktopSwitchGeneration += 1
            let generation = desktopSwitchGeneration
            desktopSwitchInProgress = true
            setCurrentSpace(connectionID, displayUUID as CFString, UInt64(bitPattern: desktop.id))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self, self.desktopSwitchGeneration == generation else { return }
                self.refreshInternal()
                if self.desktops.first(where: { $0.id == desktop.id })?.isCurrent != true {
                    HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.macosSwitchFailed", default: "macOS did not switch to the selected desktop"), icon: "exclamationmark.triangle")
                }
                self.finishDesktopSwitch()
            }
            return
        }

        if desktop.isMultiDisplay {
            if desktopSwitchInProgress {
                if queuedDesktopSwitchIDs.last != desktop.id {
                    queuedDesktopSwitchIDs.append(desktop.id)
                }
                return
            }

            pendingDesktopSwitchID = desktop.id
            desktopSwitchGeneration += 1
            desktopSwitchInProgress = true
            switchToDesktopUsingSwipe(targetID: desktop.id, generation: desktopSwitchGeneration)
            return
        }

        let keyCode: UInt16 = distance < 0 ? 123 : 124
        desktopSwitchQueue.append(contentsOf: repeatElement(keyCode, count: abs(distance)))
        pendingDesktopSwitchID = desktop.id
        desktopSwitchGeneration += 1

        guard !desktopSwitchInProgress else { return }
        desktopSwitchInProgress = true
        postNextDesktopSwitchEvent()
    }

    private func postNextDesktopSwitchEvent() {
        guard !desktopSwitchQueue.isEmpty else {
            desktopSwitchInProgress = false
            let generation = desktopSwitchGeneration
            let targetID = pendingDesktopSwitchID
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self, self.desktopSwitchGeneration == generation else { return }
                self.refreshInternal()
                if let targetID,
                   self.desktops.first(where: { $0.id == targetID })?.isCurrent != true {
                    self.desktopSwitchInProgress = true
                    self.switchToDesktopUsingSwipe(targetID: targetID, generation: generation)
                } else {
                    self.finishDesktopSwitch()
                }
            }
            return
        }

        let keyCode = desktopSwitchQueue.removeFirst()
        let source = CGEventSource(stateID: .combinedSessionState)
        guard let controlDown = CGEvent(keyboardEventSource: source, virtualKey: 59, keyDown: true),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false),
              let controlUp = CGEvent(keyboardEventSource: source, virtualKey: 59, keyDown: false) else {
            desktopSwitchQueue.removeAll()
            desktopSwitchGeneration += 1
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.cannotCreateKeyboardEvent", default: "Cannot create keyboard event"), icon: "exclamationmark.triangle")
            finishDesktopSwitch()
            return
        }

        controlDown.flags = .maskControl
        keyDown.flags = .maskControl
        keyUp.flags = .maskControl
        controlUp.flags = []
        controlDown.post(tap: .cghidEventTap)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { [weak self] in
            keyDown.post(tap: .cghidEventTap)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                keyUp.post(tap: .cghidEventTap)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                    controlUp.post(tap: .cghidEventTap)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
                        self?.postNextDesktopSwitchEvent()
                    }
                }
            }
        }
    }

    private func switchToDesktopUsingSwipe(targetID: Int64, generation: Int) {
        guard let target = desktops.first(where: { $0.id == targetID }) else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.desktopUnavailable", default: "The selected desktop is no longer available"), icon: "exclamationmark.triangle")
            finishDesktopSwitch()
            return
        }

        let displaySpaces = desktops.filter { $0.displayIndex == target.displayIndex }
        guard let targetPosition = displaySpaces.firstIndex(where: { $0.id == targetID }),
              let currentDesktop = displaySpaces.first(where: { $0.isCurrent }),
              let currentPosition = displaySpaces.firstIndex(where: { $0.id == currentDesktop.id }) else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.cannotDetermineDesktop", default: "Cannot determine the current desktop"), icon: "exclamationmark.triangle")
            finishDesktopSwitch()
            return
        }

        let distance = targetPosition - currentPosition
        guard distance != 0 else {
            finishDesktopSwitch()
            return
        }

        guard let eventTypeField = CGEventField(rawValue: 55),
              let gestureTypeField = CGEventField(rawValue: 110),
              let swipeMotionField = CGEventField(rawValue: 123),
              let swipeProgressField = CGEventField(rawValue: 124),
              let swipeVelocityField = CGEventField(rawValue: 129),
              let gesturePhaseField = CGEventField(rawValue: 132) else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.desktopSwitchUnavailable", default: "Desktop switching is unavailable on this macOS version"), icon: "exclamationmark.triangle")
            finishDesktopSwitch()
            return
        }

        let originalCursorLocation = CGEvent(source: nil)?.location
        let targetPoint = CGPoint(x: target.displayBounds.midX, y: target.displayBounds.midY)
        if !target.displayBounds.isEmpty,
           let originalCursorLocation,
           !target.displayBounds.contains(originalCursorLocation),
           CGWarpMouseCursorPosition(targetPoint) != .success {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.cannotFocusDisplay", default: "Could not focus the selected display"), icon: "exclamationmark.triangle")
            finishDesktopSwitch()
            return
        }

        guard let event = CGEvent(source: nil) else {
            if let originalCursorLocation { CGWarpMouseCursorPosition(originalCursorLocation) }
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.cannotCreateSwitchEvent", default: "Could not create a desktop-switch event"), icon: "exclamationmark.triangle")
            finishDesktopSwitch()
            return
        }

        let direction = distance > 0 ? 1.0 : -1.0
        event.setIntegerValueField(eventTypeField, value: 30)
        event.setIntegerValueField(gestureTypeField, value: 23)
        event.setIntegerValueField(swipeMotionField, value: 1)
        event.setDoubleValueField(swipeProgressField, value: direction)
        event.setDoubleValueField(swipeVelocityField, value: direction * 9999)

        func postSwipeStep(_ remaining: Int) {
            event.setIntegerValueField(gesturePhaseField, value: 1)
            event.post(tap: .cgSessionEventTap)
            event.setIntegerValueField(gesturePhaseField, value: 4)
            event.post(tap: .cgSessionEventTap)

            if remaining > 1 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                    postSwipeStep(remaining - 1)
                }
                return
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                if let originalCursorLocation { CGWarpMouseCursorPosition(originalCursorLocation) }
                guard let self, self.desktopSwitchGeneration == generation else { return }
                self.refreshInternal()
                if self.desktops.first(where: { $0.id == targetID })?.isCurrent != true {
                    HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("hud.macosSwitchFailed", default: "macOS did not switch to the selected desktop"), icon: "exclamationmark.triangle")
                }
                self.finishDesktopSwitch()
            }
        }

        postSwipeStep(abs(distance))
    }

    private func finishDesktopSwitch() {
        desktopSwitchInProgress = false
        pendingDesktopSwitchID = nil

        while !queuedDesktopSwitchIDs.isEmpty {
            let targetID = queuedDesktopSwitchIDs.removeFirst()
            guard let target = desktops.first(where: { $0.id == targetID }),
                  !target.isCurrent else {
                continue
            }
            switchToDesktop(target)
            return
        }
    }
    
    /// Cached app icon for a bundle id / app name.
    public func icon(bundleId: String, appName: String) -> NSImage {
        let key = bundleId.isEmpty ? appName : bundleId
        if let cached = iconCache[key] { return cached }
        
        let image: NSImage
        if !bundleId.isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            image = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            image = NSWorkspace.shared.icon(for: UTType.application)
        }
        iconCache[key] = image
        return image
    }
}

// MARK: - SkyLight Function Signatures

typealias SLSMainConnectionIDFn = @convention(c) () -> Int32
typealias SLSCopyManagedDisplaySpacesFn = @convention(c) (Int32) -> Unmanaged<CFArray>?
typealias SLSManagedDisplayGetCurrentSpaceFn = @convention(c) (Int32, CFString) -> UInt64
typealias SLSManagedDisplaySetCurrentSpaceFn = @convention(c) (Int32, CFString, UInt64) -> Void
typealias SLSCopyWindowsWithOptionsAndTagsFn = @convention(c) (Int32, UInt32, CFArray, UInt32, UnsafeMutablePointer<UInt64>, UnsafeMutablePointer<UInt64>) -> Unmanaged<CFArray>?
typealias SLSMoveWindowsToManagedSpaceFn = @convention(c) (Int32, CFArray, UInt64) -> Void
