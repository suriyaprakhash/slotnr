import Cocoa
import ApplicationServices

public struct TargetWindowDetails: Equatable {
    public let appName: String
    public let bundleId: String
    public let title: String
    public let frame: CGRect
    public let windowID: CGWindowID?
    public let isOnCurrentSpace: Bool
    public let isSnapped: Bool
    public let lastZone: SnapZone?
    let lastDesignerZoneID: UUID?
    let lastDesignerLayoutID: UUID?
    public let originalFrame: CGRect?
}

private typealias AXUIElementGetWindowIDFn = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError

public class WindowManager: ObservableObject {
    public static let shared = WindowManager()

    private static let axUIElementGetWindowID: AXUIElementGetWindowIDFn? = {
        let services = dlopen(
            "/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices",
            RTLD_NOW
        )
        guard let symbol = dlsym(services, "_AXUIElementGetWindow") else { return nil }
        return unsafeBitCast(symbol, to: AXUIElementGetWindowIDFn.self)
    }()
    
    @Published public var targetWindowDetails: TargetWindowDetails?

    public var canSnapTargetWindow: Bool {
        targetWindowDetails?.isOnCurrentSpace == true
    }
    
    /// The target window is identified by its stable, unique CGWindowID plus the
    /// app that owns it. The AXUIElement is never cached: an element reference is
    /// not a stable identifier, and when an app has several windows the cached
    /// reference can point at a different window. The element is re-resolved from
    /// the window id at the moment of the operation instead.
    private struct SelectedTargetWindow {
        let app: NSRunningApplication
        let desktopWindow: DesktopWindow
    }
    
    private var selectedTargetWindow: SelectedTargetWindow?
    private var selectedTargetWindowID: CGWindowID?
    
    /// Tracks the application that was active right before Slotnr took focus
    public var lastActiveApp: NSRunningApplication?
    
    private var pollTimer: Timer?
    private var axObserver: AXObserver?
    private var observedPID: pid_t = 0
    private var pendingAXRefresh: DispatchWorkItem?
    private var pendingPostSnapRefresh: DispatchWorkItem?

    private init() {
        setupObservers()
        startPolling()
    }
    
    deinit {
        stopPolling()
        teardownAXObserver()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
    
    private func setupObservers() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(didActivateApplication(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(activeSpaceDidChange(_:)),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
    }
    
    private func startPolling() {
        guard pollTimer == nil else { return }
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.refreshTargetWindow()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }
    
    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }
    
    @objc private func didActivateApplication(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        if app.bundleIdentifier != Bundle.main.bundleIdentifier && app.activationPolicy == .regular {
            // An explicitly selected window stays the target until the user changes it,
            // so we never clear the selection here. We only track the newly activated
            // app as the fallback for when nothing is selected.
            self.lastActiveApp = app
            self.refreshTargetWindow()
        }
    }
    
    @objc private func activeSpaceDidChange(_ notification: Notification) {
        refreshTargetWindow()
    }
    
    // MARK: - Live AX Resize / Move Observer
    
    private func ensureAXObserver(for pid: pid_t) {
        guard AccessibilityManager.shared.isTrusted else {
            teardownAXObserver()
            return
        }
        guard pid > 0, pid != observedPID else { return }
        teardownAXObserver()
        
        var observer: AXObserver?
        let callback: AXObserverCallback = { _, _, _, refcon in
            guard let refcon = refcon else { return }
            let manager = Unmanaged<WindowManager>.fromOpaque(refcon).takeUnretainedValue()
            manager.scheduleLiveRefreshFromAX()
        }
        
        guard AXObserverCreate(pid, callback, &observer) == .success, let observer else {
            return
        }
        
        let appElement = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let notifications: [CFString] = [
            kAXWindowResizedNotification as CFString,
            kAXWindowMovedNotification as CFString,
            kAXFocusedWindowChangedNotification as CFString,
            kAXTitleChangedNotification as CFString
        ]
        for notif in notifications {
            AXObserverAddNotification(observer, appElement, notif, refcon)
        }
        
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        self.axObserver = observer
        self.observedPID = pid
    }
    
    private func teardownAXObserver() {
        if let observer = axObserver {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        axObserver = nil
        observedPID = 0
    }
    
    private func scheduleLiveRefreshFromAX() {
        pendingAXRefresh?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.refreshTargetWindow()
            DesktopManager.shared.refresh()
        }
        pendingAXRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: work)
    }
    
    // MARK: - Target App & Window Resolution
    
    public func getTargetApplication() -> NSRunningApplication? {
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier != Bundle.main.bundleIdentifier,
           front.activationPolicy == .regular {
            return front
        }
        return lastActiveApp
    }

    public func focusedWindowID(for app: NSRunningApplication) -> CGWindowID? {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedRef) == .success,
              let focusedRef,
              CFGetTypeID(focusedRef) == AXUIElementGetTypeID() else {
            return nil
        }
        let window = focusedRef as! AXUIElement
        return cgWindowID(for: window)
            ?? DesktopManager.shared.windowID(for: app, accessibilityWindow: window)
    }
    
    public func getTargetWindowElement() -> (app: NSRunningApplication, window: AXUIElement)? {
        // An explicitly selected window is authoritative. It is keyed by its stable,
        // unique window id, and the AXUIElement is re-resolved from that id on every
        // call. An element reference is never cached: when an app has several windows
        // a cached reference can point at a different window, so the element is always
        // looked up fresh from the window id.
        if let selected = selectedTargetWindow,
           let selectedID = selectedTargetWindowID,
           selected.desktopWindow.id == selectedID,
           let element = resolveTargetElement(selected.desktopWindow) {
            return (selected.app, element)
        }

        // Fall back to the frontmost (or last active) app's window.
        guard let app = getTargetApplication() else { return nil }
        let pid = app.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)
        
        // 1. Try focused window
        var focusedRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedRef) == .success,
           let win = focusedRef {
            return (app, win as! AXUIElement)
        }
        
        // 2. Try main window
        var mainRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXMainWindowAttribute as CFString, &mainRef) == .success,
           let win = mainRef {
            return (app, win as! AXUIElement)
        }
        
        // 3. Fallback: First window in windows list
        var windowsRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
           let windowList = windowsRef as? [AXUIElement],
           let firstWin = windowList.first {
            return (app, firstWin)
        }
        
        return nil
    }
    
    public func selectTargetWindow(_ target: DesktopWindow) {
        guard let app = NSRunningApplication(processIdentifier: target.ownerPID),
              app.bundleIdentifier != Bundle.main.bundleIdentifier else {
            selectedTargetWindow = nil
            selectedTargetWindowID = nil
            return
        }
        
        lastActiveApp = app
        selectedTargetWindowID = target.id
        // Store the stable identity (app + window id) only. The AXUIElement is
        // re-resolved from the window id at operation time, never cached.
        selectedTargetWindow = SelectedTargetWindow(app: app, desktopWindow: target)
        refreshTargetWindow()
    }

    public func raiseSelectedTargetWindow() {
        guard let selectedTargetWindow else {
            lastActiveApp?.activate(options: [.activateIgnoringOtherApps])
            return
        }
        if let element = resolveTargetElement(selectedTargetWindow.desktopWindow) {
            let result = AXUIElementPerformAction(element, kAXRaiseAction as CFString)
            if result != .success {
                selectedTargetWindow.app.activate(options: [.activateIgnoringOtherApps])
            }
            return
        }
        selectedTargetWindow.app.activate(options: [.activateIgnoringOtherApps])
    }
    
    /// Resolves the AXUIElement for a target window from its stable, unique window id.
    /// The window id is the authoritative identity; the element is looked up fresh each
    /// time rather than cached, so the operation always targets the selected window even
    /// when the app has several same-titled windows across different desktops.
    private func resolveTargetElement(_ desktopWindow: DesktopWindow) -> AXUIElement? {
        return accessibilityWindow(for: desktopWindow)
    }

    public func accessibilityWindow(for desktopWindow: DesktopWindow) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(desktopWindow.ownerPID)
        var windowsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
              let windows = windowsRef as? [AXUIElement],
              !windows.isEmpty else {
            return nil
        }

        if let getWindowID = Self.axUIElementGetWindowID {
            return windows.first { window in
                var windowID: CGWindowID = 0
                return getWindowID(window, &windowID) == .success && windowID == desktopWindow.id
            }
        }

        let currentWindow = currentWindowDetails(for: desktopWindow)
        let targetTitle = currentWindow?.title ?? desktopWindow.windowName
        let targetFrame = currentWindow?.frame ?? desktopWindow.frame
        let titleMatches = windows.filter { getWindowTitle($0) == targetTitle }
        let candidates = titleMatches.isEmpty ? windows : titleMatches
        return candidates
            .compactMap { window -> (element: AXUIElement, distance: CGFloat)? in
                guard let frame = getWindowFrame(window) else { return nil }
                return (window, frameDistance(frame, targetFrame))
            }
            .min { $0.distance < $1.distance }?
            .element
    }

    public func closeWindow(_ window: AXUIElement) -> Bool {
        var closeButtonRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXCloseButtonAttribute as CFString, &closeButtonRef) == .success,
              let closeButtonRef else {
            return false
        }
        let closeButton = closeButtonRef as! AXUIElement
        return AXUIElementPerformAction(closeButton, kAXPressAction as CFString) == .success
    }
    
    private func frameDistance(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
        abs(lhs.minX - rhs.minX)
            + abs(lhs.minY - rhs.minY)
            + abs(lhs.width - rhs.width)
            + abs(lhs.height - rhs.height)
    }

    private func currentWindowDetails(for target: DesktopWindow) -> (title: String, frame: CGRect)? {
        guard let info = CGWindowListCopyWindowInfo([.optionIncludingWindow], target.id) as? [[String: Any]],
              let window = info.first,
              (window[kCGWindowOwnerPID as String] as? NSNumber)?.intValue == Int(target.ownerPID),
              let bounds = window[kCGWindowBounds as String] as? [String: Any],
              let x = bounds["X"] as? Double,
              let y = bounds["Y"] as? Double,
              let width = bounds["Width"] as? Double,
              let height = bounds["Height"] as? Double,
              width > 0,
              height > 0 else {
            return nil
        }

        return (
            window[kCGWindowName as String] as? String ?? target.windowName,
            CGRect(x: x, y: y, width: width, height: height)
        )
    }
    
    public func refreshTargetWindow() {
        guard let (app, win) = getTargetWindowElement() else {
            DispatchQueue.main.async {
                if self.targetWindowDetails != nil {
                    self.targetWindowDetails = nil
                }
            }
            return
        }
        
        ensureAXObserver(for: app.processIdentifier)
        
        let appName = app.localizedName ?? "App"
        let bundleId = app.bundleIdentifier ?? ""
        let title = getWindowTitle(win)
        guard let frame = getWindowFrame(win) else { return }
        let windowID = cgWindowID(for: win)
            ?? DesktopManager.shared.windowID(for: app, accessibilityWindow: win)
        let isOnCurrentSpace = windowID.map(DesktopManager.shared.windowIsOnCurrentSpace) ?? false
        
        let windowKey = "\(bundleId)_\(title)_\(app.processIdentifier)"
        let historyState = WindowHistoryTracker.shared.getState(for: windowKey)
        
        let details = TargetWindowDetails(
            appName: appName,
            bundleId: bundleId,
            title: title,
            frame: frame,
            windowID: windowID,
            isOnCurrentSpace: isOnCurrentSpace,
            isSnapped: historyState != nil,
            lastZone: historyState?.lastSnappedZone,
            lastDesignerZoneID: historyState?.lastDesignerZoneID,
            lastDesignerLayoutID: historyState?.lastDesignerLayoutID,
            originalFrame: historyState?.originalFrame
        )
        
        DispatchQueue.main.async {
            if self.targetWindowDetails != details {
                self.targetWindowDetails = details
            }
        }
    }
    
    // MARK: - Frame & Attribute Helpers
    
    public func getWindowFrame(_ window: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posVal = posRef, CFGetTypeID(posVal) == AXValueGetTypeID(),
              let sizeVal = sizeRef, CFGetTypeID(sizeVal) == AXValueGetTypeID() else {
            return nil
        }
        
        var point = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(posVal as! AXValue, .cgPoint, &point)
        AXValueGetValue(sizeVal as! AXValue, .cgSize, &size)
        return CGRect(origin: point, size: size)
    }

    private func cgWindowID(for window: AXUIElement) -> CGWindowID? {
        guard let getWindowID = Self.axUIElementGetWindowID else { return nil }
        var windowID: CGWindowID = 0
        guard getWindowID(window, &windowID) == .success else { return nil }
        return windowID
    }
    
    @discardableResult
    public func setWindowFrame(_ window: AXUIElement, frame: CGRect) -> Bool {
        var point = frame.origin
        var size = frame.size
        
        // Pass 1: Set position first
        guard let initialPosition = AXValueCreate(.cgPoint, &point) else { return false }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, initialPosition)
        // Pass 2: Set size
        guard let sizeValue = AXValueCreate(.cgSize, &size) else { return false }
        let sizeResult = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        // Pass 3: Re-apply position (in case previous size limited repositioning)
        guard let finalPosition = AXValueCreate(.cgPoint, &point) else { return false }
        let finalPositionResult = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, finalPosition)
        return sizeResult == .success && finalPositionResult == .success
    }
    
    public func getWindowTitle(_ window: AXUIElement) -> String {
        var titleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &titleRef) == .success,
           let title = titleRef as? String {
            return title
        }
        return ""
    }
    
    // MARK: - Screen Calculations
    
    /// Converts NSScreen visible frames into Accessibility (Quartz) coordinate space
    public func getQuartzUsableRect(for screen: NSScreen) -> CGRect {
        guard let primary = NSScreen.screens.first else {
            return screen.visibleFrame
        }
        let primaryHeight = primary.frame.height
        let qX = screen.visibleFrame.origin.x
        let qY = primaryHeight - (screen.visibleFrame.origin.y + screen.visibleFrame.height)
        let qW = screen.visibleFrame.width
        let qH = screen.visibleFrame.height
        return CGRect(x: qX, y: qY, width: qW, height: qH)
    }
    
    /// Finds which screen currently hosts the given window frame
    public func getScreen(for windowFrame: CGRect) -> NSScreen {
        let center = CGPoint(x: windowFrame.midX, y: windowFrame.midY)
        
        // Check which screen's quartz frame contains the center
        guard let primary = NSScreen.screens.first else { return NSScreen.main ?? NSScreen() }
        let primaryHeight = primary.frame.height
        
        for screen in NSScreen.screens {
            let sX = screen.frame.origin.x
            let sY = primaryHeight - (screen.frame.origin.y + screen.frame.height)
            let sFrame = CGRect(x: sX, y: sY, width: screen.frame.width, height: screen.frame.height)
            if sFrame.contains(center) {
                return screen
            }
        }
        
        return NSScreen.main ?? NSScreen.screens.first ?? NSScreen()
    }
    
    // MARK: - Snapping Operations

    @discardableResult
    public func snapActiveWindow(to zone: SnapZone) -> Bool {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return false
        }
        guard getTargetWindowElement() != nil else { return false }
        guard targetWindowIsOnCurrentSpace() else {
            showOffSpaceTargetMessage()
            return false
        }

        applySnap(to: zone)
        return true
    }

    @discardableResult
    func snapActiveWindow(to zone: DesignerZone, layout: DesignerLayout, zoneNumber: Int) -> Bool {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return false
        }
        guard zone.isValid, let (app, window) = getTargetWindowElement(),
              let currentFrame = getWindowFrame(window) else { return false }
        guard targetWindowIsOnCurrentSpace() else {
            showOffSpaceTargetMessage()
            return false
        }
        let screen = getScreen(for: currentFrame)
        let bounds = getQuartzUsableRect(for: screen)
        guard bounds.width > 0, bounds.height > 0 else { return false }
        let target = zone.targetFrame(in: bounds, gap: CGFloat(layout.effectiveGap(defaultGap: AppSettings.shared.windowGapPadding.rawValue)))
        let key = "\(app.bundleIdentifier ?? "")_\(getWindowTitle(window))_\(app.processIdentifier)"
        let tracker = WindowHistoryTracker.shared
        let previous = tracker.getState(for: key)
        let (original, toggle) = tracker.recordPreSnapState(for: key, currentFrame: currentFrame, designerLayoutID: layout.id, designerZoneID: zone.id)
        guard setWindowFrame(window, frame: toggle ? original : target) else {
            tracker.restoreState(previous, for: key)
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("window.hud.snapFailed", default: "Could not move or resize the window."), icon: "exclamationmark.triangle")
            return false
        }
        if !toggle { tracker.updateLastSnappedFrame(for: key, frame: target) }
        triggerImmediateAndSettledRefresh()
        let zoneName = LocalizationManager.shared.localizedString("designer.zoneNumber", default: "Zone %@", zoneNumber)
        let message = toggle
            ? LocalizationManager.shared.localizedString("window.hud.restoredOriginalSize", default: "Restored to Original Size")
            : LocalizationManager.shared.localizedString("window.hud.snappedTo", default: "Snapped to %@", "\(layout.name) · \(zoneName)")
        HUDOverlay.shared.show(message: message, icon: toggle ? "arrow.counterclockwise" : "rectangle.split.2x2")
        return true
    }

    @discardableResult
    public func restoreOriginalWindowSize() -> Bool {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return false
        }
        guard getTargetWindowElement() != nil else { return false }
        guard targetWindowIsOnCurrentSpace() else {
            showOffSpaceTargetMessage()
            return false
        }

        applyRestore()
        return true
    }

    // MARK: - Target Window Eligibility

    private func targetWindowIsOnCurrentSpace() -> Bool {
        let desktopManager = DesktopManager.shared
        desktopManager.refresh()
        guard let windowID = currentTargetWindowID() else { return false }
        return desktopManager.windowIsOnCurrentSpace(windowID)
    }

    private func showOffSpaceTargetMessage() {
        HUDOverlay.shared.show(
            message: LocalizationManager.shared.localizedString("window.hud.switchTargetDesktop", default: "Switch to the target window's desktop to snap"),
            icon: "exclamationmark.triangle"
        )
    }

    private func currentTargetWindowID() -> CGWindowID? {
        // When a window has been explicitly selected, its id is the authoritative
        // identity. Return it directly instead of re-deriving an id from whatever
        // element the resolution happens to land on, which can be a different window
        // of the same app when that selected window is not currently on the active
        // Space.
        if selectedTargetWindow != nil, let selectedID = selectedTargetWindowID,
           selectedTargetWindow?.desktopWindow.id == selectedID {
            return selectedID
        }
        guard let (app, window) = getTargetWindowElement() else { return nil }
        return cgWindowID(for: window)
            ?? DesktopManager.shared.windowID(for: app, accessibilityWindow: window)
    }

    // MARK: - Snap & Restore

    private func applySnap(to zone: SnapZone) {
        guard let (app, window) = getTargetWindowElement(),
              let currentFrame = getWindowFrame(window) else { return }
        DesktopManager.shared.refresh()

        let screen = getScreen(for: currentFrame)
        let usableRect = getQuartzUsableRect(for: screen)
        let gap = CGFloat(AppSettings.shared.windowGapPadding.rawValue)
        let targetFrame = zone.targetFrame(for: usableRect, gap: gap)

        let bundleId = app.bundleIdentifier ?? ""
        let title = getWindowTitle(window)
        let windowKey = "\(bundleId)_\(title)_\(app.processIdentifier)"

        // Record pre-snap state and check if toggling back to original
        let (originalFrame, shouldToggle) = WindowHistoryTracker.shared.recordPreSnapState(
            for: windowKey,
            currentFrame: currentFrame,
            requestedZone: zone
        )

        if shouldToggle {
            setWindowFrame(window, frame: originalFrame)
            triggerImmediateAndSettledRefresh()
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("window.hud.restoredOriginalSize", default: "Restored to Original Size"), icon: "arrow.counterclockwise")
        } else {
            setWindowFrame(window, frame: targetFrame)
            WindowHistoryTracker.shared.updateLastSnappedFrame(for: windowKey, frame: targetFrame)
            triggerImmediateAndSettledRefresh()
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("window.hud.snappedTo", default: "Snapped to %@", zone.title), icon: zone.iconName)
        }
    }

    private func applyRestore() {
        guard let (app, window) = getTargetWindowElement() else { return }
        DesktopManager.shared.refresh()
        let bundleId = app.bundleIdentifier ?? ""
        let title = getWindowTitle(window)
        let windowKey = "\(bundleId)_\(title)_\(app.processIdentifier)"

        guard let original = WindowHistoryTracker.shared.getOriginalFrame(for: windowKey) else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("window.hud.noPreviousSize", default: "No previous size recorded"), icon: "exclamationmark.circle")
            return
        }

        setWindowFrame(window, frame: original)
        WindowHistoryTracker.shared.removeHistory(for: windowKey)
        triggerImmediateAndSettledRefresh()
        HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString("window.hud.restoredOriginalPosition", default: "Restored Original Size & Position"), icon: "arrow.counterclockwise")
    }

    private func triggerImmediateAndSettledRefresh() {
        refreshTargetWindow()
        DesktopManager.shared.refresh()
        
        // Re-read after 150ms so apps that clamp or animate AX resize settle accurately.
        pendingPostSnapRefresh?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.refreshTargetWindow()
            DesktopManager.shared.refresh()
        }
        pendingPostSnapRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }
}
