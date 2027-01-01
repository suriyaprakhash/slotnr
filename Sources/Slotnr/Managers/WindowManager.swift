import Cocoa
import ApplicationServices
import Combine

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
    private var globalMouseMonitor: Any?
    private var dragSnappingObserver: AnyCancellable?
    private var dragKeyTap: CFMachPort?
    private var dragKeyTapSource: CFRunLoopSource?
    private var dragCycleDown = false
    private var magneticDragStart: CGPoint?
    private var magneticDragBegan = false
    private var magneticLayoutIndex = 0
    private var magneticDragTarget: MagneticDragTarget?
    private var magneticDragWindow: MagneticDragWindow?
    private var magneticDragOptionClickTime: TimeInterval?
    private var recentlyHiddenApps: [(app: NSRunningApplication, time: TimeInterval)] = []

    private struct MagneticDragWindow {
        let app: NSRunningApplication
        let id: CGWindowID
        let initialBounds: CGRect
    }

    private enum MagneticDragTarget {
        case basic(SnapZone)
        case custom(DesignerLayout, DesignerZone)
    }

    enum MagneticDragLayout: Equatable {
        case basic
        case custom(DesignerLayout)

        var zoneCount: Int {
            switch self {
            case .basic: return SnapZone.allCases.count
            case .custom(let layout): return layout.zones.count
            }
        }
    }

    private var magneticLayouts: [MagneticDragLayout] {
        let designer = DesignerManager.shared
        return Self.magneticLayouts(saved: designer.configuration.layouts,
                                    designerEnabled: designer.designerEnabled,
                                    showsOnlyCustomLayouts: designer.showsOnlyCustomLayouts)
    }

    static func magneticModifiersActive(
        _ flags: NSEvent.ModifierFlags,
        required: ShortcutModifiers = .defaultActivation,
        enabled: Bool = true
    ) -> Bool {
        guard enabled, !required.isEmpty else { return false }
        return ShortcutModifier.allCases.allSatisfy { modifier in
            !required.contains(ShortcutModifiers(rawValue: modifier.rawValue))
                || flags.contains(eventFlag(for: modifier))
        }
    }

    static func eventFlag(for modifier: ShortcutModifier) -> NSEvent.ModifierFlags {
        switch modifier {
        case .control: return .control
        case .option: return .option
        case .shift: return .shift
        case .command: return .command
        }
    }

    static func magneticLayouts(saved: [DesignerLayout], designerEnabled: Bool,
                                showsOnlyCustomLayouts: Bool) -> [MagneticDragLayout] {
        let custom = designerEnabled ? saved.filter { !$0.zones.isEmpty }.map(MagneticDragLayout.custom) : []
        return (showsOnlyCustomLayouts && !custom.isEmpty ? [] : [.basic]) + custom
    }

    static func nextMagneticLayout(
        keyCode: Int64,
        wasCycleDown: Bool,
        modifiers: NSEvent.ModifierFlags,
        required: ShortcutModifiers = .defaultActivation,
        cycle: ShortcutModifier = .shift,
        current: Int,
        count: Int
    ) -> Int? {
        guard cycle.keyCodes.contains(keyCode), !wasCycleDown,
              modifiers.contains(eventFlag(for: cycle)),
              magneticModifiersActive(modifiers, required: required), count > 1 else { return nil }
        return (min(max(0, current), count - 1) + 1) % count
    }

    private init() {
        setupObservers()
        startPolling()
        setupMagneticDragMonitoring()
        dragSnappingObserver = AppSettings.shared.$dragSnappingEnabled
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] enabled in
                guard !enabled, let self else { return }
                self.cancelMagneticPreview()
                self.stopDragKeyTap()
                self.magneticDragStart = nil
                self.magneticDragTarget = nil
                self.magneticDragWindow = nil
                self.magneticLayoutIndex = 0
            }
    }
    
    deinit {
        stopPolling()
        teardownAXObserver()
        if let monitor = globalMouseMonitor { NSEvent.removeMonitor(monitor) }
        stopDragKeyTap()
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
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(didHideApplication(_:)),
            name: NSWorkspace.didHideApplicationNotification,
            object: nil
        )
    }

    @objc private func didHideApplication(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        let now = ProcessInfo.processInfo.systemUptime
        recentlyHiddenApps.removeAll { now - $0.time > 5 }
        recentlyHiddenApps.append((app, now))
        unhideAppsHiddenByDragClick()
    }

    /// macOS hides the current app when another app's window is Option-clicked. Undo that
    /// only when the click turned into a snap drag, so plain Option-clicks keep working.
    private func unhideAppsHiddenByDragClick() {
        guard magneticDragBegan,
              let clickTime = magneticDragOptionClickTime,
              let dragged = magneticDragWindow else { return }
        for (app, time) in recentlyHiddenApps
        where time > clickTime - 0.1 && time < clickTime + 1 && app.processIdentifier != dragged.app.processIdentifier {
            app.unhide()
        }
    }

    private func setupMagneticDragMonitoring() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            guard let self else { return }
            switch event.type {
            case .leftMouseDown:
                let point = event.cgEvent?.location ?? self.quartzPoint(forCocoaPoint: NSEvent.mouseLocation)
                self.magneticDragOptionClickTime = event.modifierFlags.contains(.option) ? event.timestamp : nil
                self.beginMagneticDragCandidate(at: point)
            case .leftMouseDragged:
                self.updateMagneticDrag(modifiers: event.modifierFlags)
            case .leftMouseUp:
                self.finishMagneticDrag(modifiers: event.modifierFlags)
            default:
                break
            }
        }

    }

    private func startDragKeyTap(modifiers: NSEvent.ModifierFlags) {
        dragCycleDown = modifiers.contains(Self.eventFlag(for: AppSettings.shared.dragCycleModifier))
        guard dragKeyTap == nil else { return }
        let mask = CGEventMask(1) << CGEventType.flagsChanged.rawValue
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let manager = Unmanaged<WindowManager>.fromOpaque(context).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let tap = manager.dragKeyTap {
                        NSLog("Slotnr: Drag keyboard event tap disabled; re-enabling")
                        CGEvent.tapEnable(tap: tap, enable: true)
                    }
                    return Unmanaged.passUnretained(event)
                }
                if type == .flagsChanged {
                    if let flags = NSEvent(cgEvent: event)?.modifierFlags {
                        let settings = AppSettings.shared
                        let wasCycleDown = manager.dragCycleDown
                        manager.dragCycleDown = flags.contains(WindowManager.eventFlag(for: settings.dragCycleModifier))
                        if !WindowManager.magneticModifiersActive(flags, required: settings.dragActivationModifiers) {
                            manager.cancelMagneticPreview()
                        } else if manager.magneticDragBegan,
                                  let next = WindowManager.nextMagneticLayout(
                                      keyCode: event.getIntegerValueField(.keyboardEventKeycode),
                                      wasCycleDown: wasCycleDown,
                                      modifiers: flags,
                                      required: settings.dragActivationModifiers,
                                      cycle: settings.dragCycleModifier,
                                      current: manager.magneticLayoutIndex,
                                      count: manager.magneticLayouts.count
                                  ) {
                            manager.magneticLayoutIndex = next
                            manager.updateMagneticDrag(modifiers: flags)
                        }
                    }
                    return Unmanaged.passUnretained(event)
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            NSLog("Slotnr: Could not start drag keyboard event tap")
            return
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        dragKeyTap = tap
        dragKeyTapSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func stopDragKeyTap() {
        if let source = dragKeyTapSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let tap = dragKeyTap {
            CFMachPortInvalidate(tap)
        }
        dragKeyTapSource = nil
        dragKeyTap = nil
        dragCycleDown = false
    }

    /// A drag counts as moving a window only when the window follows it. A move shifts
    /// both edges and the center on an axis; resizing keeps an edge, or with Option the
    /// center, in place. Tiled windows can also change size as they start moving.
    static func isWindowMove(from initial: CGRect, to current: CGRect) -> Bool {
        func moved(_ min: CGFloat, _ max: CGFloat, _ newMin: CGFloat, _ newMax: CGFloat) -> Bool {
            min != newMin && max != newMax && abs((newMin + newMax) - (min + max)) > 2
        }
        return moved(initial.minX, initial.maxX, current.minX, current.maxX)
            || moved(initial.minY, initial.maxY, current.minY, current.maxY)
    }

    private func windowServerBounds(for id: CGWindowID) -> CGRect? {
        guard let info = (CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]])?.first,
              let bounds = info[kCGWindowBounds as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: bounds)
    }

    private func quartzPoint(forCocoaPoint point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: (NSScreen.screens.first?.frame.height ?? 0) - point.y)
    }

    private func dragWindow(at point: CGPoint) -> (app: NSRunningApplication, window: AXUIElement)? {
        var element: AXUIElement?
        if AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &element) == .success,
           let element {
            var windowRef: CFTypeRef?
            let result = AXUIElementCopyAttributeValue(element, kAXWindowAttribute as CFString, &windowRef)
            let window: AXUIElement
            if result == .success, let windowRef, CFGetTypeID(windowRef) == AXUIElementGetTypeID() {
                window = windowRef as! AXUIElement
            } else {
                window = element
            }
            var pid: pid_t = 0
            if AXUIElementGetPid(window, &pid) == .success,
               let app = NSRunningApplication(processIdentifier: pid),
               app.bundleIdentifier != Bundle.main.bundleIdentifier,
               app.activationPolicy == .regular {
                return (app, window)
            }
            return nil
        }

        guard let (app, window) = getTargetWindowElement(),
              let frame = getWindowFrame(window),
              frame.contains(point) else { return nil }
        return (app, window)
    }

    private func beginMagneticDragCandidate(at point: CGPoint) {
        magneticDragWindow = nil
        guard AppSettings.shared.dragSnappingEnabled,
              AccessibilityManager.shared.isTrusted,
              let (app, window) = dragWindow(at: point),
              Self.enabledSystemDragTiling().isEmpty else {
            magneticDragStart = nil
            return
        }
        // Clicks on non-window elements such as the desktop have no window to identify.
        guard let id = cgWindowID(for: window) ?? DesktopManager.shared.windowID(for: app, accessibilityWindow: window),
              let bounds = windowServerBounds(for: id) else {
            magneticDragStart = nil
            return
        }
        magneticDragWindow = MagneticDragWindow(app: app, id: id, initialBounds: bounds)
        magneticDragStart = CGPoint(x: point.x, y: (NSScreen.screens.first?.frame.height ?? 0) - point.y)
        magneticDragBegan = false
        magneticLayoutIndex = 0
        magneticDragTarget = nil
    }

    private func updateMagneticDrag(modifiers: NSEvent.ModifierFlags) {
        guard let start = magneticDragStart else { return }
        guard Self.magneticModifiersActive(modifiers, required: AppSettings.shared.dragActivationModifiers, enabled: AppSettings.shared.dragSnappingEnabled) else {
            cancelMagneticPreview()
            return
        }
        let point = NSEvent.mouseLocation
        if !magneticDragBegan {
            guard hypot(point.x - start.x, point.y - start.y) >= 8,
                  let dragged = magneticDragWindow,
                  let bounds = windowServerBounds(for: dragged.id),
                  Self.isWindowMove(from: dragged.initialBounds, to: bounds) else { return }
            magneticDragBegan = true
            unhideAppsHiddenByDragClick()
            startDragKeyTap(modifiers: modifiers)
        }
        guard let screen = screen(containingCocoaPoint: point) else {
            magneticDragTarget = nil
            HUDOverlay.shared.hideDragPreview()
            return
        }

        let layouts = magneticLayouts
        guard !layouts.isEmpty else { return }
        magneticLayoutIndex = min(magneticLayoutIndex, layouts.count - 1)
        let layout = layouts[magneticLayoutIndex]
        let quartzUsable = getQuartzUsableRect(for: screen)
        let overlayPoint = CGPoint(x: point.x - screen.frame.minX, y: screen.frame.maxY - point.y)
        let selectedIndex = DragSnapGrid.index(at: overlayPoint, count: layout.zoneCount, in: screen.frame.size)
        var highlightedQuartzRect: CGRect?
        let layoutName: String
        var zoneName: String?

        switch layout {
        case .basic:
            layoutName = LocalizationManager.shared.localizedString("overlay.basicLayout", default: "Basic")
            if let index = selectedIndex {
                let zone = SnapZone.allCases[index]
                magneticDragTarget = .basic(zone)
                let frame = zone.targetFrame(for: quartzUsable, gap: CGFloat(AppSettings.shared.windowGapPadding.rawValue))
                highlightedQuartzRect = frame
                zoneName = zone.title
            } else {
                magneticDragTarget = nil
            }
        case .custom(let designerLayout):
            layoutName = designerLayout.name
            let gap = CGFloat(designerLayout.effectiveGap(defaultGap: AppSettings.shared.windowGapPadding.rawValue))
            if let index = selectedIndex {
                let zone = designerLayout.zones[index]
                magneticDragTarget = .custom(designerLayout, zone)
                highlightedQuartzRect = zone.targetFrame(in: quartzUsable, gap: gap)
                zoneName = LocalizationManager.shared.localizedString("designer.zoneNumber", default: "Zone %@", index + 1)
            } else {
                magneticDragTarget = nil
            }
        }

        let highlighted = highlightedQuartzRect.map { overlayRect(forQuartzRect: $0, on: screen) }
        HUDOverlay.shared.showDragGridPreview(
            on: screen,
            highlightedZone: highlighted,
            layoutName: layoutName,
            zoneName: zoneName,
            layout: layout,
            selectedIndex: selectedIndex
        )
    }

    private func cancelMagneticPreview() {
        guard magneticDragBegan else { return }
        magneticDragBegan = false
        magneticDragTarget = nil
        HUDOverlay.shared.hideDragPreview()
    }

    private func finishMagneticDrag(modifiers: NSEvent.ModifierFlags) {
        stopDragKeyTap()
        defer {
            if magneticDragBegan { HUDOverlay.shared.hideDragPreview() }
            magneticDragStart = nil
            magneticDragBegan = false
            magneticDragTarget = nil
            magneticDragWindow = nil
            magneticLayoutIndex = 0
        }
        guard magneticDragBegan,
              Self.magneticModifiersActive(modifiers, required: AppSettings.shared.dragActivationModifiers, enabled: AppSettings.shared.dragSnappingEnabled) else {
            return
        }

        if let target = magneticDragTarget, let dragged = magneticDragWindow {
            DesktopManager.shared.refresh()
            guard DesktopManager.shared.windowIsOnCurrentSpace(dragged.id),
                  let window = accessibilityWindow(for: dragged) else {
                NSLog("Slotnr: Could not resolve the dragged window on the current space")
                return
            }
            switch target {
            case .basic(let zone):
                applySnap(to: zone, app: dragged.app, window: window, fromDrag: true)
            case .custom(let layout, let zone):
                if let index = layout.zones.firstIndex(where: { $0.id == zone.id }) {
                    snapWindow(to: zone, layout: layout, zoneNumber: index + 1, app: dragged.app, window: window, fromDrag: true)
                }
            }
        }
    }

    private func accessibilityWindow(for dragged: MagneticDragWindow) -> AXUIElement? {
        let application = AXUIElementCreateApplication(dragged.app.processIdentifier)
        var windowsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXWindowsAttribute as CFString, &windowsRef) == .success,
              let windows = windowsRef as? [AXUIElement] else { return nil }
        return windows.first { window in
            (cgWindowID(for: window) ?? DesktopManager.shared.windowID(for: dragged.app, accessibilityWindow: window)) == dragged.id
        }
    }

    private func screen(containingCocoaPoint point: CGPoint) -> NSScreen? {
        NSScreen.screens.first(where: { $0.frame.contains(point) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    /// The macOS drag-to-tile options, by their `com.apple.WindowManager` keys.
    enum SystemDragTiling: String, CaseIterable {
        case screenEdges = "EnableTilingByEdgeDrag"
        case menuBar = "EnableTopTilingByEdgeDrag"
        case optionKey = "EnableTilingOptionAccelerator"
    }

    /// Drag snapping stays off while any of these is on, because both would act on the same drag.
    static func enabledSystemDragTiling(read: (String) -> Bool? = systemTilingPreference) -> Set<SystemDragTiling> {
        guard #available(macOS 15, *) else { return [] }
        // macOS leaves a key unset until the user changes it, and each option is on by default.
        return Set(SystemDragTiling.allCases.filter { read($0.rawValue) ?? true })
    }

    private static func systemTilingPreference(_ key: String) -> Bool? {
        let domain = "com.apple.WindowManager" as CFString
        CFPreferencesAppSynchronize(domain)
        return CFPreferencesCopyAppValue(key as CFString, domain) as? Bool
    }

    func openSystemTilingSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension"),
              NSWorkspace.shared.open(url) else {
            NSLog("Slotnr: Could not open macOS Desktop & Dock settings")
            return
        }
    }

    private func cocoaFrame(forQuartzFrame frame: CGRect) -> CGRect {
        guard let primary = NSScreen.screens.first else { return frame }
        return CGRect(
            x: frame.origin.x,
            y: primary.frame.height - frame.maxY,
            width: frame.width,
            height: frame.height
        )
    }

    private func overlayRect(forQuartzRect rect: CGRect, on screen: NSScreen) -> CGRect {
        let cocoaRect = cocoaFrame(forQuartzFrame: rect)
        let localX = cocoaRect.minX - screen.frame.minX
        let localCocoaY = cocoaRect.minY - screen.frame.minY
        let topY = screen.frame.height - localCocoaY - cocoaRect.height
        return CGRect(x: localX, y: topY, width: cocoaRect.width, height: cocoaRect.height)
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
        // Right after launch no app switch has been observed yet, so adopt
        // whichever app owns the window directly behind Slotnr.
        if lastActiveApp == nil {
            lastActiveApp = frontmostOtherApplication()
        }
        return lastActiveApp
    }

    private func frontmostOtherApplication() -> NSRunningApplication? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
        return Self.candidatePIDs(in: windows, excluding: ProcessInfo.processInfo.processIdentifier)
            .lazy
            .compactMap { NSRunningApplication(processIdentifier: $0) }
            .first { $0.bundleIdentifier != Bundle.main.bundleIdentifier && $0.activationPolicy == .regular }
    }

    /// Owners of ordinary (layer 0) windows, in the front-to-back order given.
    static func candidatePIDs(in windows: [[String: Any]], excluding ownPID: pid_t) -> [pid_t] {
        windows.compactMap { window in
            guard (window[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let pid = (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  pid != ownPID else { return nil }
            return pid
        }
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
        
        let windowKey = historyKey(for: app, window: win, windowID: windowID)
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

    private func historyKey(for app: NSRunningApplication, window: AXUIElement, windowID: CGWindowID? = nil) -> String {
        if let id = windowID ?? cgWindowID(for: window) ?? DesktopManager.shared.windowID(for: app, accessibilityWindow: window) {
            return "\(app.processIdentifier)_window_\(id)"
        }
        return "\(app.bundleIdentifier ?? "")_\(getWindowTitle(window))_\(app.processIdentifier)"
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
    
    // MARK: - Slot Placement

    /// Where the app's focused window sits, or nil when it cannot be read.
    func slotPlacement(for app: NSRunningApplication) -> SlotPlacement? {
        guard AccessibilityManager.shared.isTrusted else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.25)
        var windowRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &windowRef) == .success,
              let windowRef, CFGetTypeID(windowRef) == AXUIElementGetTypeID(),
              let frame = getWindowFrame(windowRef as! AXUIElement) else { return nil }

        let screen = getScreen(for: frame)
        let bounds = getQuartzUsableRect(for: screen)
        let gap = AppSettings.shared.windowGapPadding.rawValue
        var targets = SnapZone.allCases.map { $0.targetFrame(for: bounds, gap: CGFloat(gap)) }

        let designer = DesignerManager.shared
        if designer.designerEnabled {
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            let display = DesignerDisplayManager.connectedDisplays().first { $0.id == number?.stringValue }
            for layout in designer.configuration.layouts where display?.matches(layout.resolution) == true {
                targets += layout.zones.map {
                    $0.targetFrame(in: bounds, gap: CGFloat(layout.effectiveGap(defaultGap: gap)))
                }
            }
        }

        targets += SlotManager.shared.slots.flatMap(\.windows)
            .filter { $0.bundleId == app.bundleIdentifier }
            .map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }

        return SlotPlacement(inSlot: targets.contains { SlotPlacement.matches(frame, $0) },
                             coverage: SlotPlacement.coverage(of: frame, in: bounds))
    }

    // MARK: - Snapping Operations

    static func autoAlignDesktop(in desktops: [DesktopInfo], activeWindowID: CGWindowID) -> DesktopInfo? {
        desktops.first { desktop in
            guard desktop.isCurrent,
                  let window = desktop.windows.first(where: { $0.id == activeWindowID }) else { return false }
            return desktop.displayBounds.contains(CGPoint(x: window.frame.midX, y: window.frame.midY))
        }
    }

    static func autoAlignCandidates(in desktop: DesktopInfo) -> [DesktopWindow] {
        var seen = Set<CGWindowID>()
        return desktop.windows.filter {
            seen.insert($0.id).inserted
                && desktop.displayBounds.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY))
        }
    }

    func autoAlignCurrentDisplay() {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return
        }
        let desktopManager = DesktopManager.shared
        desktopManager.refresh()
        guard let activeApp = getTargetApplication(),
              let activeID = focusedWindowID(for: activeApp),
              let desktop = Self.autoAlignDesktop(in: desktopManager.desktops, activeWindowID: activeID),
              let activeWindow = desktop.windows.first(where: { $0.id == activeID }) else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString(
                "window.hud.autoAlignUnavailable", default: "Could not identify the active window's desktop."
            ), icon: "exclamationmark.triangle")
            return
        }

        let screen = getScreen(for: activeWindow.frame)
        let bounds = getQuartzUsableRect(for: screen)
        var eligible: [(app: NSRunningApplication, window: AXUIElement, id: CGWindowID, frame: CGRect)] = []
        var skipped = 0
        for candidate in Self.autoAlignCandidates(in: desktop) {
            guard let app = NSRunningApplication(processIdentifier: candidate.ownerPID),
                  !app.isHidden else { continue }
            guard let window = accessibilityWindow(for: candidate),
                  (cgWindowID(for: window) ?? desktopManager.windowID(for: app, accessibilityWindow: window)) == candidate.id,
                  !eligible.contains(where: { CFEqual($0.window, window) }),
                  let frame = getWindowFrame(window) else {
                skipped += 1
                continue
            }
            var movable = DarwinBoolean(false)
            var resizable = DarwinBoolean(false)
            var fullscreen: CFTypeRef?
            var subrole: CFTypeRef?
            let isFullscreen = AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &fullscreen) == .success
                && (fullscreen as? Bool == true)
            let hasStandardSubrole = AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subrole) == .success
                && (subrole as? String == kAXStandardWindowSubrole as String)
            guard !isFullscreen, hasStandardSubrole,
                  AXUIElementIsAttributeSettable(window, kAXPositionAttribute as CFString, &movable) == .success,
                  AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &resizable) == .success,
                  movable.boolValue, resizable.boolValue else {
                skipped += 1
                continue
            }
            eligible.append((app, window, candidate.id, frame))
        }

        let frames = AutoAlignGrid.frames(count: eligible.count, in: bounds, gap: CGFloat(AppSettings.shared.windowGapPadding.rawValue))
        guard !frames.isEmpty else {
            HUDOverlay.shared.show(message: LocalizationManager.shared.localizedString(
                "window.hud.autoAlignNone", default: "No windows could be aligned on this display."
            ), icon: "exclamationmark.triangle")
            return
        }
        var aligned = 0
        for (target, frame) in zip(eligible, frames) {
            let succeeded = setWindowFrame(target.window, frame: frame)
            let actual = getWindowFrame(target.window)
            if let actual, actual != target.frame {
                let key = historyKey(for: target.app, window: target.window, windowID: target.id)
                WindowHistoryTracker.shared.recordAutoAlign(for: key, currentFrame: target.frame, alignedFrame: actual)
            }
            if succeeded, let actual, frameDistance(actual, frame) <= 4 {
                aligned += 1
            } else {
                skipped += 1
                NSLog("Slotnr: Could not align window \(target.id) to the requested frame")
            }
        }
        triggerImmediateAndSettledRefresh()
        let message = skipped == 0
            ? LocalizationManager.shared.localizedString("window.hud.autoAlignDone", default: "Aligned %@ windows.", aligned)
            : LocalizationManager.shared.localizedString("window.hud.autoAlignPartial", default: "Aligned %@ windows; %@ could not be aligned.", aligned, skipped)
        HUDOverlay.shared.show(message: message, icon: skipped == 0 ? "rectangle.split.2x2" : "exclamationmark.triangle")
    }

    @discardableResult
    public func snapActiveWindow(to zone: SnapZone) -> Bool {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return false
        }
        guard let (app, window) = getTargetWindowElement() else { return false }
        guard targetWindowIsOnCurrentSpace() else {
            showOffSpaceTargetMessage()
            return false
        }

        applySnap(to: zone, app: app, window: window)
        return true
    }

    @discardableResult
    func snapActiveWindow(to zone: DesignerZone, layout: DesignerLayout, zoneNumber: Int) -> Bool {
        guard AccessibilityManager.shared.isTrusted else {
            AccessibilityManager.shared.requestPermission()
            return false
        }
        guard zone.isValid, let (app, window) = getTargetWindowElement() else { return false }
        guard targetWindowIsOnCurrentSpace() else {
            showOffSpaceTargetMessage()
            return false
        }
        return snapWindow(to: zone, layout: layout, zoneNumber: zoneNumber, app: app, window: window)
    }

    @discardableResult
    private func snapWindow(to zone: DesignerZone, layout: DesignerLayout, zoneNumber: Int,
                            app: NSRunningApplication, window: AXUIElement, fromDrag: Bool = false) -> Bool {
        guard zone.isValid, let currentFrame = getWindowFrame(window) else { return false }
        let screen = getScreen(for: currentFrame)
        let bounds = getQuartzUsableRect(for: screen)
        guard bounds.width > 0, bounds.height > 0 else { return false }
        let target = zone.targetFrame(in: bounds, gap: CGFloat(layout.effectiveGap(defaultGap: AppSettings.shared.windowGapPadding.rawValue)))
        let key = historyKey(for: app, window: window)
        let tracker = WindowHistoryTracker.shared
        let previous = tracker.getState(for: key)
        let (original, toggle) = tracker.recordPreSnapState(for: key, currentFrame: currentFrame, designerLayoutID: layout.id, designerZoneID: zone.id, allowsToggle: !fromDrag)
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

    private func applySnap(to zone: SnapZone, app: NSRunningApplication, window: AXUIElement, fromDrag: Bool = false) {
        guard let currentFrame = getWindowFrame(window) else { return }
        DesktopManager.shared.refresh()

        let screen = getScreen(for: currentFrame)
        let usableRect = getQuartzUsableRect(for: screen)
        let gap = CGFloat(AppSettings.shared.windowGapPadding.rawValue)
        let targetFrame = zone.targetFrame(for: usableRect, gap: gap)

        let windowKey = historyKey(for: app, window: window)

        // Record pre-snap state and check if toggling back to original
        let (originalFrame, shouldToggle) = WindowHistoryTracker.shared.recordPreSnapState(
            for: windowKey,
            currentFrame: currentFrame,
            requestedZone: zone,
            allowsToggle: !fromDrag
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
        let windowKey = historyKey(for: app, window: window)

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
