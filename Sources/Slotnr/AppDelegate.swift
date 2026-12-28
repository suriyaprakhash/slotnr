import Cocoa
import FirebaseCore
import FirebaseAnalytics
import Sparkle
import SwiftUI

public class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    public static var shared: AppDelegate?
    
    private var statusItem: NSStatusItem?
    private var popover: NSPopover = NSPopover()
    private var eventMonitor: Any?
    private var isMainWindowDismissed = false
    private var onboardingWindow: NSWindow?
    private var updaterController: SPUStandardUpdaterController?
    public var mainWindow: NSWindow?
    
    public func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        // Firebase is only configured when the GoogleService-Info.plist is bundled.
        // Local development builds without the plist simply run without analytics
        // instead of crashing; a release build always bundles it.
        if Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            FirebaseApp.configure()
            // The Settings toggle is the single source of truth; mirror the stored
            // value into the Analytics SDK on every launch.
            applyAnalyticsSetting(AppSettings.shared.analyticsEnabled)
            if AppSettings.shared.analyticsEnabled {
                Analytics.logEvent("slotnr_launched", parameters: [
                    "app_version": (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "unknown"
                ])
            }
        }
        applyTheme(AppSettings.shared.theme)
        
        // Run as regular GUI app so Dock icon appears and window is visible
        NSApp.setActivationPolicy(.regular)
        
        setupUpdater()
        setupMainMenu()
        
        if AppSettings.shared.showMenuBarIcon {
            setupStatusItem()
        }
        setupPopover()
        setupMainWindow()
        setupSpaceFollowing()
        
        // Show main window on launch so user immediately sees the app
        showMainWindow()
        
        // Start services
        HotkeyManager.shared.registerHotkeys()
        AccessibilityManager.shared.checkPermission()

        showAccessibilityOnboardingIfNeeded()
    }

    public func applyTheme(_ theme: AppTheme) {
        switch theme {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    // MARK: - Accessibility Onboarding

    /// The onboarding popup appears on every launch while macOS hasn't
    /// trusted Slotnr yet, so users always know where to enable the
    /// permission. Closing the popup (X button or "Maybe Later") skips it
    /// until the next launch.
    ///
    /// The popup is a true modal window: it is centered over the dashboard
    /// window and runs in a modal session, so the dashboard can't be
    /// interacted with until the user acts on the popup. It is positioned
    /// relative to the dashboard's frame and inherits its space, so it never
    /// jumps to a different desktop or screen.
    private func showAccessibilityOnboardingIfNeeded() {
        guard !AccessibilityManager.shared.isTrusted else { return }

        let onboarding = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 560),
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        onboarding.title = "Enable Accessibility"
        onboarding.titleVisibility = .hidden
        onboarding.titlebarAppearsTransparent = true
        onboarding.isMovableByWindowBackground = true
        // The popup has its own Skip button, so the traffic lights aren't
        // needed and would only add clutter.
        onboarding.standardWindowButton(.closeButton)?.isHidden = true
        onboarding.standardWindowButton(.miniaturizeButton)?.isHidden = true
        onboarding.standardWindowButton(.zoomButton)?.isHidden = true
        onboarding.contentViewController = NSHostingController(
            rootView: AccessibilityOnboardingView { [weak self] in
                self?.hideAccessibilityOnboarding()
            }
        )
        onboarding.isReleasedWhenClosed = false
        onboarding.delegate = self
        onboardingWindow = onboarding

        // Center the popup over the dashboard window (its "parent") rather
        // than the screen, so it always appears on top of the window the
        // user is looking at.
        if let parent = mainWindow?.frame {
            let x = parent.midX - onboarding.frame.width / 2
            let y = parent.midY - onboarding.frame.height / 2
            onboarding.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            onboarding.center()
        }

        // Keep the popup on the same desktop/screen as the dashboard so it
        // doesn't jump to a different space.
        onboarding.collectionBehavior = mainWindow?.collectionBehavior ?? [.managed]

        // Mark the dashboard as unavailable while the popup is open and dim it,
        // so it is visually clear the window cannot be acted on until the user
        // responds to the popup.
        AccessibilityManager.shared.isOnboardingPresented = true
        mainWindow?.alphaValue = 0.5

        onboarding.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // Run the popup in a modal session so the dashboard is disabled until
        // the user acts on it. `runModal` blocks until the window is closed.
        NSApp.runModal(for: onboarding)
    }

    private func hideAccessibilityOnboarding() {
        AccessibilityManager.shared.isOnboardingPresented = false
        mainWindow?.alphaValue = 1.0
        guard let window = onboardingWindow else { return }
        // End the modal session before hiding the window so the run loop is
        // not left waiting on a window that is no longer on screen.
        NSApp.stopModal()
        window.orderOut(nil)
        onboardingWindow = nil
    }

    public func windowWillClose(_ notification: Notification) {
        if let window = notification.object as? NSWindow, window === onboardingWindow {
            AccessibilityManager.shared.isOnboardingPresented = false
            mainWindow?.alphaValue = 1.0
            onboardingWindow = nil
        }
    }
    
    public func applicationWillTerminate(_ notification: Notification) {
        HotkeyManager.shared.unregisterHotkeys()
        AccessibilityManager.shared.stopPolling()
    }
    
    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }
    
    // MARK: - Main Dashboard Window
    
    public func setupMainWindow() {
        let visibleFrame = NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let availableFrame = visibleFrame.insetBy(dx: 24, dy: 24)
        let initialSize = NSSize(
            width: min(1600, max(880, availableFrame.width)),
            height: min(1400, max(720, availableFrame.height))
        )
        let initialFrame = NSRect(
            x: visibleFrame.midX - initialSize.width / 2,
            y: visibleFrame.midY - initialSize.height / 2,
            width: initialSize.width,
            height: initialSize.height
        )
        let window = NSWindow(
            contentRect: initialFrame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.minSize = NSSize(width: min(880, initialSize.width), height: min(720, initialSize.height))
        window.title = "Slotnr"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        // The window follows the user: a space-change observer (registered in
        // setupSpaceFollowing) moves it to the desktop the user is working on,
        // so it never stays pinned to the space it was opened on.
        window.contentViewController = NSHostingController(rootView: MainDashboardView())
        window.isReleasedWhenClosed = false
        window.delegate = self
        self.mainWindow = window
    }
    
    @objc public func showMainWindow() {
        presentMainWindow(onSpaceID: nil)
    }

    private func presentMainWindow(onSpaceID spaceID: Int64?) {
        isMainWindowDismissed = false
        if mainWindow == nil {
            setupMainWindow()
        }
        if let spaceID {
            _ = moveMainWindow(toSpaceID: spaceID)
        } else {
            bringMainWindowToCurrentSpace()
        }
        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    /// Moves the main window to the desktop the user is currently working on.
    private func bringMainWindowToCurrentSpace() {
        guard let toSpaceID = DesktopManager.shared.currentDesktopForRecall()?.id else { return }
        _ = moveMainWindow(toSpaceID: toSpaceID)
    }

    /// Moves the dashboard window to a specific desktop without switching
    /// desktops or raising the app window.
    @discardableResult
    public func moveMainWindow(toSpaceID spaceID: Int64) -> Bool {
        guard let window = mainWindow,
              DesktopManager.shared.desktops.contains(where: { $0.id == spaceID }) else { return false }
        let windowID = CGWindowID(window.windowNumber)
        guard !DesktopManager.shared.window(windowID, isOnSpaceID: spaceID) else { return true }
        return DesktopManager.shared.moveWindow(windowID, toSpaceID: spaceID)
    }

    // MARK: - Space Following

    /// The dashboard window follows the user across desktops: whenever the
    /// active space changes, the window moves to the desktop the user is now
    /// working on instead of staying on the space it was opened on.
    private func setupSpaceFollowing() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(activeSpaceDidChange(_:)),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(followActivatedApplication(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    @objc private func followActivatedApplication(_ notification: Notification) {
        guard AppSettings.shared.followSelectedWindow,
              !isMainWindowDismissed,
              let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier != Bundle.main.bundleIdentifier,
              app.activationPolicy == .regular else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self,
                  !self.isMainWindowDismissed,
                  self.mainWindow?.isVisible == true,
                  NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else { return }
            let desktopManager = DesktopManager.shared
            desktopManager.refresh()
            guard let windowID = WindowManager.shared.focusedWindowID(for: app),
                  let desktop = desktopManager.desktops.first(where: {
                      $0.isCurrent && $0.windows.contains(where: { $0.id == windowID })
                  }),
                  let targetWindow = desktop.windows.first(where: { $0.id == windowID }) else { return }
            DashboardViewModel.shared.selectedDesktopID = desktop.id
            DashboardViewModel.shared.selectedFilmWindowID = windowID
            WindowManager.shared.selectTargetWindow(targetWindow)
            self.presentMainWindow(onSpaceID: desktop.id)
        }
    }

    @objc private func activeSpaceDidChange(_ notification: Notification) {
        // A dismissed (hidden) dashboard stays hidden; it moves when it is
        // shown again, which already targets the current desktop.
        guard AppSettings.shared.followSelectedWindow,
              !isMainWindowDismissed,
              mainWindow?.isVisible == true else { return }
        bringMainWindowToCurrentSpace()
    }

    public func hideMainWindow() {
        isMainWindowDismissed = true
        mainWindow?.orderOut(nil)
    }
    
    public func windowShouldClose(_ sender: NSWindow) -> Bool {
        // Hide window instead of quitting so background hotkeys and menu bar remain active
        hideMainWindow()
        return false
    }
    
    // MARK: - Status Bar Item
    
    public func setStatusItemVisible(_ visible: Bool) {
        if visible {
            if statusItem == nil {
                setupStatusItem()
            }
        } else {
            closePopover(nil)
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
            }
        }
    }
    
    private func setupStatusItem() {
        guard statusItem == nil else { return }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
               let image = NSImage(contentsOf: iconURL) {
                image.size = NSSize(width: 18, height: 18)
                image.isTemplate = false
                button.image = image
            } else {
                button.title = "◧"
            }
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }
    
    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp {
            showContextMenu(sender)
        } else {
            togglePopover(sender)
        }
    }
    
    private func setupPopover() {
        popover.contentSize = NSSize(width: 340, height: 420)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: MenuBarView())
    }
    
    public func togglePopover(_ sender: AnyObject?) {
        if popover.isShown {
            closePopover(sender)
        } else {
            showPopover(sender)
        }
    }
    
    public func showPopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button else { return }
        
        WindowManager.shared.refreshTargetWindow()
        
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.closePopover(nil)
        }
    }
    
    public func closePopover(_ sender: AnyObject?) {
        popover.performClose(sender)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
    
    private func showContextMenu(_ sender: NSStatusBarButton) {
        let menu = NSMenu()
        
        let titleItem = NSMenuItem(title: "Slotnr", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)
        menu.addItem(NSMenuItem.separator())
        
        // Open Full Window
        menu.addItem(NSMenuItem(title: "Open Slotnr Window...", action: #selector(showMainWindow), keyEquivalent: "o"))
        menu.addItem(NSMenuItem.separator())
        
        // Recall Slots submenu
        let recallMenu = NSMenu()
        for i in 1...SlotManager.maxSlotCount {
            let slot = SlotManager.shared.slot(for: i)
            let name = slot?.name ?? "Slot \(i)"
            let status = (slot?.isEmpty ?? true) ? " (Empty)" : ""
            let item = NSMenuItem(title: "Recall \(name)\(status)", action: #selector(contextRecallSlot(_:)), keyEquivalent: i <= SlotManager.quickShortcutSlotCount ? "\(i)" : "")
            item.keyEquivalentModifierMask = [.control, .option]
            item.tag = i
            item.isEnabled = !(slot?.isEmpty ?? true)
            recallMenu.addItem(item)
        }
        let recallItem = NSMenuItem(title: "Recall Layout Slot", action: nil, keyEquivalent: "")
        recallItem.submenu = recallMenu
        menu.addItem(recallItem)
        
        // Save Slots submenu
        let saveMenu = NSMenu()
        for i in 1...SlotManager.maxSlotCount {
            let slot = SlotManager.shared.slot(for: i)
            let name = slot?.name ?? "Slot \(i)"
            let item = NSMenuItem(title: "Save to \(name)", action: #selector(contextSaveSlot(_:)), keyEquivalent: i <= SlotManager.quickShortcutSlotCount ? "\(i)" : "")
            item.keyEquivalentModifierMask = [.control, .option, .shift]
            item.tag = i
            saveMenu.addItem(item)
        }
        let saveItem = NSMenuItem(title: "Save Current Layout to Slot", action: nil, keyEquivalent: "")
        saveItem.submenu = saveMenu
        menu.addItem(saveItem)
        
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Check Accessibility Permission", action: #selector(checkAccessibility), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit Slotnr", action: #selector(quitApp), keyEquivalent: "q"))
        
        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }
    
    @objc private func contextRecallSlot(_ sender: NSMenuItem) {
        SlotManager.shared.restoreLayout(from: sender.tag)
    }
    
    @objc private func contextSaveSlot(_ sender: NSMenuItem) {
        SlotManager.shared.saveCurrentLayout(to: sender.tag)
    }
    
    @objc private func checkAccessibility() {
        AccessibilityManager.shared.requestPermission()
    }
    
    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
    
    // MARK: - Main Menu Bar
    
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    private func setupUpdater() {
        guard let publicKey = Bundle.main.infoDictionary?["SUPublicEDKey"] as? String,
              !publicKey.isEmpty,
              Bundle.main.infoDictionary?["SUFeedURL"] is String else { return }

        updaterController = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        // The Settings toggle is the single source of truth; mirror the stored
        // value into the updater on every launch.
        applyAutoUpdateSetting(AppSettings.shared.autoUpdateEnabled)
    }

    /// Applies the "Automatic updates" setting to Sparkle: when on, the
    /// updater checks for new versions on its own and installs them when
    /// available; when off, no checks run until the user asks for one.
    public func setAutoUpdateEnabled(_ enabled: Bool) {
        applyAutoUpdateSetting(enabled)
    }

    private func applyAutoUpdateSetting(_ enabled: Bool) {
        guard let updater = updaterController?.updater else { return }
        updater.automaticallyChecksForUpdates = enabled
        updater.automaticallyDownloadsUpdates = enabled
    }

    /// Runs an update check now and shows Sparkle's standard progress UI.
    public func checkForUpdatesManually() {
        updaterController?.updater.checkForUpdates()
    }

    // MARK: - Analytics

    /// Applies the "Share anonymous usage data" setting: when on, the Firebase
    /// Analytics SDK records and sends events; when off, collection is disabled
    /// so nothing leaves the machine. No-ops in builds without the plist, where
    /// the SDK is not configured.
    public func setAnalyticsEnabled(_ enabled: Bool) {
        applyAnalyticsSetting(enabled)
    }

    private func applyAnalyticsSetting(_ enabled: Bool) {
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }
        Analytics.setAnalyticsCollectionEnabled(enabled)
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()
        
        // App Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        
        let aboutItem = NSMenuItem(title: "About Slotnr", action: #selector(showAboutWindow), keyEquivalent: "")
        aboutItem.target = self
        appMenu.addItem(aboutItem)
        let updatesItem = NSMenuItem(title: "Check for Updates…", action: nil, keyEquivalent: "")
        if let updaterController {
            updatesItem.target = updaterController
            updatesItem.action = #selector(SPUStandardUpdaterController.checkForUpdates(_:))
        } else {
            updatesItem.isEnabled = false
        }
        appMenu.addItem(updatesItem)
        appMenu.addItem(NSMenuItem.separator())
        
        appMenu.addItem(NSMenuItem(title: "Hide Slotnr", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        let hideOthersItem = NSMenuItem(title: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthersItem)
        appMenu.addItem(NSMenuItem(title: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: ""))
        appMenu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: "Quit Slotnr", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        appMenu.addItem(quitItem)
        
        // Help Menu
        let helpMenuItem = NSMenuItem()
        mainMenu.addItem(helpMenuItem)
        let helpMenu = NSMenu(title: "Help")
        helpMenuItem.submenu = helpMenu
        
        let websiteItem = NSMenuItem(title: "Visit Website", action: #selector(openWebsite), keyEquivalent: "")
        websiteItem.target = self
        helpMenu.addItem(websiteItem)
        
        let feedbackItem = NSMenuItem(title: "Share Feedback", action: #selector(sendFeedback), keyEquivalent: "")
        feedbackItem.target = self
        helpMenu.addItem(feedbackItem)
        
        let supportItem = NSMenuItem(title: "Support", action: #selector(openSupport), keyEquivalent: "")
        supportItem.target = self
        helpMenu.addItem(supportItem)
        
        NSApp.mainMenu = mainMenu
        // Point AppKit's help menu at a detached empty menu so it doesn't
        // inject the Spotlight search field into the "Help" menu above.
        NSApp.helpMenu = NSMenu(title: "")
    }
    
    @objc private func openWebsite() {
        if let url = URL(string: "https://slotnr.suriyaprakhash.com/") {
            NSWorkspace.shared.open(url)
        }
    }
    
    @objc private func sendFeedback() {
        let body = """
        Slotnr feedback

        App version: \(appVersion)
        macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)

        Your feedback:

        """
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "contact@suriyaprakhash.com"
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Slotnr feedback"),
            URLQueryItem(name: "body", value: body)
        ]
        if let url = components.url {
            NSWorkspace.shared.open(url)
        }
    }
    
    @objc private func openSupport() {
        if let url = URL(string: "https://buymeacoffee.com/suriyaprakhash") {
            NSWorkspace.shared.open(url)
        }
    }
    
    // MARK: - About Window
    
    private var aboutWindow: NSWindow?
    
    @objc public func showAboutWindow() {
        if aboutWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 296),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "About Slotnr"
            window.isReleasedWhenClosed = false
            window.center()
            window.contentViewController = NSHostingController(rootView: AboutSlotnrView())
            self.aboutWindow = window
        }
        aboutWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
