import SwiftUI
import AppKit
import ApplicationServices
import UniformTypeIdentifiers

public struct SidebarScrollMetrics: Equatable {
    let thumbHeight: CGFloat
    let thumbPosition: CGFloat
    let isScrollable: Bool
}

enum SupportDestination: String, CaseIterable, Identifiable {
    case buyMeACoffee
    case justAThanks
    case githubSponsors

    var id: String { rawValue }

    var url: URL {
        switch self {
        case .buyMeACoffee: URL(string: "https://www.buymeacoffee.com/suriyaprakhash")!
        case .justAThanks: URL(string: "https://justathanks.com/suriyaprakhash")!
        case .githubSponsors: URL(string: "https://github.com/sponsors/suriyaprakhash")!
        }
    }

    var localizationKey: String {
        switch self {
        case .buyMeACoffee: "about.support.buyMeACoffee"
        case .justAThanks: "about.support.justAThanks"
        case .githubSponsors: "about.support.githubSponsors"
        }
    }

    var defaultLabel: String {
        switch self {
        case .buyMeACoffee: "Buy me a coffee"
        case .justAThanks: "Just a Thanks"
        case .githubSponsors: "GitHub Sponsors"
        }
    }

    var systemImage: String {
        switch self {
        case .buyMeACoffee: "cup.and.saucer"
        case .justAThanks: "indianrupeesign"
        case .githubSponsors: "heart"
        }
    }
}

public enum DashboardTab: String, CaseIterable, Identifiable {
    case workspaces = "Workspace"
    case designer = "Designer"
    case metrics = "Metrics"
    case settings = "Settings"
    
    public var id: String { rawValue }
    
    var iconName: String {
        switch self {
        case .workspaces: return "square.grid.2x2.fill"
        case .designer: return "pencil.and.ruler"
        case .metrics: return "chart.bar"
        case .settings: return "gearshape"
        }
    }

    /// Localization key for the tab's display name.
    var localizationKey: String {
        switch self {
        case .workspaces: return "tab.workspace"
        case .designer: return "designer.tab"
        case .metrics: return "metrics.tab"
        case .settings: return "tab.settings"
        }
    }
}

/// Sections of the Settings tab. When Settings is selected, the left pane shows
/// these main headers and the right pane renders the chosen section.
public enum SettingsSection: String, CaseIterable, Identifiable {
    case general = "General & Startup"
    case snapping = "Snapping & Layouts"
    case recall = "Workspace Recall Behavior"
    case shortcuts = "Shortcuts"
    case appearance = "Appearance & Language"
    case updates = "Updates"
    case privacy = "Privacy & Analytics"
    case about = "About Slotnr"
    
    public var id: String { rawValue }
    
    var iconName: String {
        switch self {
        case .general: return "power"
        case .snapping: return "rectangle.split.2x1"
        case .recall: return "rectangle.2.swap"
        case .shortcuts: return "keyboard"
        case .appearance: return "paintbrush"
        case .updates: return "arrow.triangle.2.circlepath"
        case .about: return "info.circle"
        case .privacy: return "lock.shield"
        }
    }

    /// Localization key for the section's display name in the sidebar.
    var localizationKey: String {
        switch self {
        case .general: return "sidebar.general"
        case .snapping: return "sidebar.snapping"
        case .recall: return "sidebar.recall"
        case .shortcuts: return "sidebar.shortcuts"
        case .appearance: return "sidebar.appearance"
        case .updates: return "sidebar.updates"
        case .privacy: return "sidebar.privacy"
        case .about: return "sidebar.about"
        }
    }
}

struct SettingsSearchItem: Identifiable {
    let id: String
    let section: SettingsSection
    let titleKey: String
    let defaultTitle: String
    var subtitleKey: String? = nil
    var defaultSubtitle: String? = nil
    var keywords: [String] = []

    func matches(_ query: String, additionalText: [String] = []) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return false }
        let searchableText = (
            [defaultTitle, defaultSubtitle ?? "", section.rawValue] + keywords + additionalText
        )
        .joined(separator: " ")
        .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)

        return terms.allSatisfy { searchableText.contains(String($0).folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: .current
        )) }
    }
}

struct SettingsSearchGroup: Identifiable {
    let section: SettingsSection
    let items: [SettingsSearchItem]

    var id: SettingsSection { section }
}

enum SettingsSearchCatalog {
    static let items: [SettingsSearchItem] = [
        .init(id: "launch-at-login", section: .general, titleKey: "general.launchAtLogin", defaultTitle: "Launch Slotnr at login", subtitleKey: "general.launchAtLogin.subtitle", defaultSubtitle: "Automatically start in the Menu Bar when you log into your Mac.", keywords: ["startup"]),
        .init(id: "menu-bar-icon", section: .general, titleKey: "general.showInMenuBar", defaultTitle: "Show Slotnr icon in Menu Bar", subtitleKey: "general.showInMenuBar.subtitle", defaultSubtitle: "Quickly recall workspaces and snap windows without opening this window.", keywords: ["menu bar", "status item"]),
        .init(id: "keep-snapping-after-quit", section: .general, titleKey: "general.keepSnappingAfterQuit", defaultTitle: "Keep snapping after Quit", subtitleKey: "general.keepSnappingAfterQuit.subtitle", defaultSubtitle: "Quit closes the window and Dock icon but leaves Slotnr running. Use Quit Completely to stop it.", keywords: ["background", "quit"]),
        .init(id: "follow-selected-window", section: .general, titleKey: "general.followSelectedWindow", defaultTitle: "Follow selected window", subtitleKey: "general.followSelectedWindow.subtitle", defaultSubtitle: "Move Slotnr to the desktop selected in the window list when switching apps or spaces.", keywords: ["spaces", "desktop"]),
        .init(id: "enable-metrics", section: .general, titleKey: "metrics.enable", defaultTitle: "Enable Metrics tab", keywords: ["cpu", "memory", "gpu", "apps"]),
        .init(id: "track-activity", section: .privacy, titleKey: "metrics.track", defaultTitle: "Track active app time", keywords: ["history", "metrics", "slot"]),
        .init(id: "clear-workspace-slots", section: .general, titleKey: "settings.savedLayouts.workspace", defaultTitle: "Workspace slots", subtitleKey: "settings.savedLayouts.workspace.subtitle", defaultSubtitle: "Remove all saved workspaces from the Workspace tab.", keywords: ["clear", "delete", "reset", "factory"]),
        .init(id: "clear-designer-layouts", section: .general, titleKey: "settings.savedLayouts.designer", defaultTitle: "Designer layouts", subtitleKey: "settings.savedLayouts.designer.subtitle", defaultSubtitle: "Remove all saved custom layouts from Designer.", keywords: ["clear", "delete", "reset", "factory"]),
        .init(id: "window-gap", section: .snapping, titleKey: "workspace.gapPadding", defaultTitle: "Window Gap Padding", subtitleKey: "workspace.gapPadding.subtitle", defaultSubtitle: "Leave clean breathing room between snapped windows.", keywords: ["spacing", "gap"]),
        .init(id: "drag-to-snap", section: .snapping, titleKey: "workspace.dragSnap", defaultTitle: "Drag to snap", subtitleKey: "workspace.dragSnap.subtitle", defaultSubtitle: "Hold the chosen keys while dragging to show layouts.", keywords: ["drag snapping"]),
        .init(id: "drag-screen-blur", section: .snapping, titleKey: "workspace.dragSnap.screenBlur", defaultTitle: "Overlay screen blur", subtitleKey: "workspace.dragSnap.screenBlur.subtitle", defaultSubtitle: "Blur behind the drag overlay. 0% is fully transparent.", keywords: ["transparency", "opacity"]),
        .init(id: "drag-zone-blur", section: .snapping, titleKey: "workspace.dragSnap.zoneBlur", defaultTitle: "Overlay zone blur", subtitleKey: "workspace.dragSnap.zoneBlur.subtitle", defaultSubtitle: "Blur of the zone under the pointer. 0% is fully transparent.", keywords: ["transparency", "opacity", "preview"]),
        .init(id: "drag-title", section: .snapping, titleKey: "workspace.dragSnap.showTitle", defaultTitle: "Show layout and zone name", subtitleKey: "workspace.dragSnap.showTitle.subtitle", defaultSubtitle: "Display the names at the top of the screen while dragging.", keywords: ["overlay"]),
        .init(id: "reset-overlay", section: .snapping, titleKey: "workspace.dragSnap.reset", defaultTitle: "Reset Overlay to Defaults", keywords: ["restore"]),
        .init(id: "reset-shortcuts", section: .shortcuts, titleKey: "shortcuts.reset", defaultTitle: "Reset Shortcuts to Defaults", keywords: ["restore", "hotkey"]),
        .init(id: "drag-activation-keys", section: .shortcuts, titleKey: "workspace.dragSnap.activation", defaultTitle: "Drag activation keys", keywords: ["shortcut", "modifier", "keyboard"]),
        .init(id: "layout-cycle-key", section: .shortcuts, titleKey: "workspace.dragSnap.cycle", defaultTitle: "Change layout key", keywords: ["shortcut", "cycle", "modifier", "keyboard"]),
        .init(id: "macos-window-tiling", section: .snapping, titleKey: "workspace.macosTiling", defaultTitle: "macOS window tiling", subtitleKey: "workspace.macosTiling.subtitle", defaultSubtitle: "Change edge-drag and Option-drag tiling in Desktop & Dock → Windows.", keywords: ["system settings"]),
        .init(id: "enable-designer", section: .snapping, titleKey: "designer.enableDesigner", defaultTitle: "Enable layout designer", keywords: ["custom layouts"]),
        .init(id: "custom-layouts-only", section: .snapping, titleKey: "workspace.customLayoutsOnly", defaultTitle: "Show only custom layouts in Workspace and Quick Menu Window", subtitleKey: "workspace.customLayoutsOnly.subtitle", defaultSubtitle: "Hide the basic snap buttons in Workspace. Needs at least one saved layout.", keywords: ["designer"]),
        .init(id: "layout-transfer", section: .snapping, titleKey: "transfer.enableLayoutTransfer", defaultTitle: "Enable export and import in Workspace and Designer", subtitleKey: "transfer.enableLayoutTransfer.subtitle", defaultSubtitle: "Show export and import actions for workspaces and layout templates.", keywords: ["backup", "json"]),
        .init(id: "auto-launch-closed-apps", section: .recall, titleKey: "workspace.autoLaunchClosed", defaultTitle: "Auto-launch closed apps on Recall", subtitleKey: "workspace.autoLaunchClosed.subtitle", defaultSubtitle: "If an app saved in a slot isn't running, open it before tiling.", keywords: ["restore", "launch"]),
        .init(id: "hide-after-recall", section: .recall, titleKey: "workspace.hideAfterRecall", defaultTitle: "Hide Slotnr window after recalling a slot", subtitleKey: "workspace.hideAfterRecall.subtitle", defaultSubtitle: "Focus immediately on your restored workspace apps.", keywords: ["restore", "focus"]),
        .init(id: "recall-shortcut", section: .shortcuts, titleKey: "shortcuts.recallSlots", defaultTitle: "Recall Workspace Slots 1 – 9", subtitleKey: "shortcuts.modifiers", defaultSubtitle: "Global shortcut modifiers; may override other apps.", keywords: ["shortcut", "hotkey", "keyboard", "modifier"]),
        .init(id: "capture-shortcut", section: .shortcuts, titleKey: "shortcuts.captureSlots", defaultTitle: "Capture Current Space to Slot 1 – 9", subtitleKey: "shortcuts.modifiers", defaultSubtitle: "Global shortcut modifiers; may override other apps.", keywords: ["shortcut", "hotkey", "keyboard", "modifier"]),
        .init(id: "window-snapping-shortcut", section: .shortcuts, titleKey: "shortcuts.snap.title", defaultTitle: "Window Snapping", subtitleKey: "shortcuts.modifiers", defaultSubtitle: "Global shortcut modifiers; may override other apps.", keywords: ["shortcut", "hotkey", "keyboard", "modifier", "tiling"]),
        .init(id: "auto-align-shortcut", section: .shortcuts, titleKey: "shortcuts.autoAlign", defaultTitle: "Auto-align windows", keywords: ["grid", "tile", "display", "keyboard"]),
        .init(id: "theme", section: .appearance, titleKey: "appearance.language.theme", defaultTitle: "Theme", subtitleKey: "appearance.language.theme.subtitle", defaultSubtitle: "Choose the appearance used throughout Slotnr.", keywords: ["appearance", "light", "dark", "system"]),
        .init(id: "preview-window-limit", section: .appearance, titleKey: "preview.windowLimit", defaultTitle: "Preview window limit", subtitleKey: "preview.windowLimit.subtitle", defaultSubtitle: "Maximum windows shown in desktop and saved layout previews.", keywords: ["desktop", "windows"]),
        .init(id: "preview-layers", section: .appearance, titleKey: "preview.layers", defaultTitle: "Show window layers", subtitleKey: "preview.layers.subtitle", defaultSubtitle: "Separate overlapping windows in the live desktop preview.", keywords: ["3d", "desktop", "stacking"]),
        .init(id: "scroll-type", section: .appearance, titleKey: "appearance.language.scrollType", defaultTitle: "Scroll Type", subtitleKey: "appearance.language.scrollType.subtitle", defaultSubtitle: "Choose how scroll indicators appear in Slotnr's panes.", keywords: ["scrollbar"]),
        .init(id: "language", section: .appearance, titleKey: "appearance.language.appLanguage", defaultTitle: "Language", subtitleKey: "appearance.language.appLanguage.subtitle", defaultSubtitle: "Choose the language used for the Slotnr interface.", keywords: ["translation", "locale"]),
        .init(id: "automatic-updates", section: .updates, titleKey: "updates.automatic", defaultTitle: "Automatic updates", subtitleKey: "updates.automatic.subtitle", defaultSubtitle: "Look for a new Slotnr version in the background and install it when available.", keywords: ["sparkle"]),
        .init(id: "check-for-updates", section: .updates, titleKey: "updates.check", defaultTitle: "Check for updates", subtitleKey: "updates.check.description", defaultSubtitle: "Look for a new version right away, even when automatic updates are off.", keywords: ["update now"]),
        .init(id: "accessibility-permission", section: .privacy, titleKey: "privacy.accessibility", defaultTitle: "Accessibility", subtitleKey: "privacy.accessibility.subtitle", defaultSubtitle: "Slotnr needs Accessibility access to snap, save, and recall window layouts.", keywords: ["permission", "privacy", "access"]),
        .init(id: "anonymous-analytics", section: .privacy, titleKey: "privacy.analytics", defaultTitle: "Share anonymous usage data", subtitleKey: "privacy.analytics.subtitle", defaultSubtitle: "Send Slotnr anonymous event data to Google Analytics to help understand how the app is used. No personal information is collected.", keywords: ["analytics", "tracking", "telemetry"]),
        .init(id: "app-version", section: .about, titleKey: "about.version", defaultTitle: "Version", keywords: ["about", "release"]),
        .init(id: "license", section: .about, titleKey: "about.license.section", defaultTitle: "License", keywords: ["gpl", "open source"]),
        .init(id: "feedback", section: .about, titleKey: "about.feedback", defaultTitle: "Share feedback", keywords: ["email", "contact"]),
        .init(id: "website", section: .about, titleKey: "about.website", defaultTitle: "Visit website", keywords: ["support", "help"])
    ]

    static func matchingGroups(
        for query: String,
        isAvailable: (SettingsSearchItem) -> Bool = { _ in true },
        localizedText: (SettingsSearchItem) -> [String] = { _ in [] }
    ) -> [SettingsSearchGroup] {
        let matches = items.filter {
            isAvailable($0) && $0.matches(query, additionalText: localizedText($0))
        }
        return SettingsSection.allCases.compactMap { section in
            let sectionMatches = matches.filter { $0.section == section }
            return sectionMatches.isEmpty ? nil : SettingsSearchGroup(section: section, items: sectionMatches)
        }
    }
}

public class DashboardViewModel: ObservableObject {
    public static let shared = DashboardViewModel()
    
    @Published public var selectedTab: DashboardTab = .workspaces
    @Published public var selectedSettingsSection: SettingsSection = .general
    @Published public var selectedDesktopID: Int64? = nil
    @Published public var selectedFilmWindowID: CGWindowID? = nil
    @Published public var filmRollSelectedOnly: Bool = true
    @Published public var hoveredSavedSlotID: Int? = nil
    @Published public var hoveredSnapZone: SnapZone? = nil
    @Published public var hoveredDesignerZoneID: UUID? = nil
    @Published public var hoveredDesignerZonePreviewRect: CGRect? = nil
    @Published public var hoveredCardZone: SnapZone? = nil
    @Published public var stageSnapZone: SnapZone = .leftHalf
    @Published public var slotSearchText: String = ""
    @Published public var selectedSlotDisplayFilter: String? = nil
    
    /// IDs of the spaces that were current the last time the desktops list was
    /// observed. Used to notice space switches that happen outside the app so
    /// the stage follows the desktop the user is actually on.
    public var previousCurrentSpaceIDs: Set<Int64> = []
    
    /// Resolves which desktop the dashboard should select after a refresh.
    ///
    /// An explicit pin wins, unless the pinned desktop vanished or the set of
    /// current spaces changed (the user switched desktops outside the app) —
    /// then the selection follows the current desktop on the display whose
    /// space switched, falling back to the caller-supplied preferred current
    /// desktop (resolved against the display under the pointer) and finally to
    /// the first current desktop.
    public func resolvedSelectionID(
        in desktops: [DesktopInfo],
        pinnedID: Int64?,
        previousCurrentIDs: Set<Int64>,
        preferredCurrentID: Int64? = nil
    ) -> Int64? {
        let current = desktops.filter { $0.isCurrent }
        let currentSet = Set(current.map { $0.id })
        let pinStillExists = pinnedID.map { id in desktops.contains { $0.id == id } } ?? false
        let spaceSetChanged = !previousCurrentIDs.isEmpty && currentSet != previousCurrentIDs
        
        if pinStillExists && !spaceSetChanged {
            return pinnedID
        }
        if spaceSetChanged,
           let switched = current.first(where: { !previousCurrentIDs.contains($0.id) }) {
            return switched.id
        }
        if let preferredCurrentID, currentSet.contains(preferredCurrentID) {
            return preferredCurrentID
        }
        return current.first?.id ?? desktops.first?.id
    }

    func matchesSlotSearch(_ slot: LayoutSlot, query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        return slot.displayName.localizedCaseInsensitiveContains(query)
            || slot.windows.contains { $0.appName.localizedCaseInsensitiveContains(query) }
            || slot.displaySummary.localizedCaseInsensitiveContains(query)
    }

    func matchesSlotDisplayFilter(_ slot: LayoutSlot, value: String?) -> Bool {
        guard let value else { return true }
        return slot.displaySummary.localizedCaseInsensitiveContains(value)
    }

    func stagePreviewAspectRatio(referenceSize: CGSize?, fallbackSize: CGSize) -> CGFloat {
        func isValid(_ size: CGSize) -> Bool {
            size.width.isFinite && size.height.isFinite && size.width > 100 && size.height > 100
        }
        let size = referenceSize.flatMap { isValid($0) ? $0 : nil }
            ?? (isValid(fallbackSize) ? fallbackSize : CGSize(width: 1512, height: 982))
        return size.width / size.height
    }

    func stagePreviewDimensions(referenceSize: CGSize?) -> (width: Int, height: Int)? {
        guard let size = referenceSize,
              size.width > 100, size.height > 100,
              let width = Int(exactly: size.width.rounded(.towardZero)),
              let height = Int(exactly: size.height.rounded(.towardZero)) else { return nil }
        return (width, height)
    }

    public func sidebarScrollMetrics(
        viewportHeight: CGFloat,
        contentHeight: CGFloat,
        scrollOffset: CGFloat
    ) -> SidebarScrollMetrics {
        let viewport = max(0, viewportHeight)
        let overflow = max(0, contentHeight - viewport)
        guard overflow > 1, viewport > 0 else {
            return SidebarScrollMetrics(thumbHeight: 0, thumbPosition: 0, isScrollable: false)
        }

        let thumbHeight = min(viewport, max(28, viewport * viewport / max(contentHeight, 1)))
        let scrolled = min(overflow, max(0, -scrollOffset))
        let progress = scrolled / overflow
        let thumbPosition = progress * max(0, viewport - thumbHeight)

        return SidebarScrollMetrics(
            thumbHeight: thumbHeight,
            thumbPosition: thumbPosition,
            isScrollable: true
        )
    }

    public func sidebarScrollActiveTick(
        viewportHeight: CGFloat,
        contentHeight: CGFloat,
        scrollOffset: CGFloat
    ) -> Int {
        let tickCount = 6
        let scrollRange = max(0, contentHeight - max(0, viewportHeight))
        guard scrollRange > 1 else { return 0 }

        let progress = min(1, max(0, -scrollOffset / scrollRange))
        return Int((progress * CGFloat(tickCount - 1)).rounded())
    }
    
    private init() {}
}

private enum SavedLayoutClearTarget: Equatable {
    case workspaceSlots
    case designerLayouts
}

public struct MainDashboardView: View {
    @ObservedObject var accessibilityManager = AccessibilityManager.shared
    @ObservedObject var windowManager = WindowManager.shared
    @ObservedObject var slotManager = SlotManager.shared
    @ObservedObject var desktopManager = DesktopManager.shared
    @ObservedObject var viewModel = MenuBarViewModel.shared
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject private var hotkeyManager = HotkeyManager.shared
    @ObservedObject var dashboardVM = DashboardViewModel.shared
    @ObservedObject private var designerManager = DesignerManager.shared
    @ObservedObject private var metricsManager = MetricsManager.shared
    @ObservedObject private var localizationManager = LocalizationManager.shared
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var appearanceWatcher = SystemAppearanceWatcher.shared
    @State private var sidebarScrollOffset: CGFloat = 0
    @State private var sidebarContentHeight: CGFloat = 0
    @State private var designerScrollOffset: CGFloat = 0
    @State private var designerContentHeight: CGFloat = 0
    @State private var designerSeekRequest: ScrollSeekRequest?
    @State private var metricsSearchText = ""
    @State private var metricsScrollOffset: CGFloat = 0
    @State private var metricsContentHeight: CGFloat = 0
    @State private var metricsSeekRequest: ScrollSeekRequest?
    @State private var mainScrollOffset: CGFloat = 0
    @State private var mainContentHeight: CGFloat = 0
    @State private var filmScrollOffset: CGFloat = 0
    @State private var filmViewportWidth: CGFloat = 0
    @State private var filmContentWidth: CGFloat = 0
    @State private var settingsSearchText = ""
    @State private var settingsScrollOffset: CGFloat = 0
    @State private var settingsContentHeight: CGFloat = 0
    @State private var settingsSeekRequest: ScrollSeekRequest?
    /// Card width (204) plus the film roll's 10pt spacing, so an
    /// arrow step moves exactly one window card.
    private let filmCardStep: CGFloat = 214
    @State private var sidebarSeekRequest: ScrollSeekRequest?
    @State private var mainSeekRequest: ScrollSeekRequest?
    @State private var filmSeekRequest: ScrollSeekRequest?
    @State private var dropTargetSlotID: Int?
    @State private var dropTargetLayoutID: UUID?
    @State private var designerSearchText = ""
    @State private var hoveredSlotDisplayTag: String?
    @State private var selectedDesignerLayoutID: UUID?
    @State private var designerDisplays: [DesignerDisplayInfo] = []
    @State private var layoutTransferStatus: String?
    @State private var pendingSavedLayoutClear: SavedLayoutClearTarget?
    @State private var savedLayoutClearError: String?
    @State private var confirmsMetricsClear = false
    @State private var systemDragTiling = WindowManager.enabledSystemDragTiling()
    private var systemDragTilingEnabled: Bool { !systemDragTiling.isEmpty }
    
    public init() {}

    private var reorderAnimation: Animation {
        reduceMotion
            ? .linear(duration: 0)
            : .interpolatingSpring(mass: 0.9, stiffness: 220, damping: 24)
    }
    
    private var filledSlotCount: Int {
        slotManager.slots.filter { !$0.isEmpty }.count
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? localizationManager.localizedString("about.unknown", default: "Unknown")
    }

    private var appBuildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? localizationManager.localizedString("about.unknown", default: "Unknown")
    }

    private var showsBetaNotice: Bool {
        Bundle.main.infoDictionary?["SlotnrShowsBetaNotice"] as? Bool ?? true
    }

    private var betaNoticeText: String {
        Bundle.main.infoDictionary?["SlotnrBetaNoticeText"] as? String
            ?? localizationManager.localizedString("workspace.betaNotice", default: "This is not the final version.")
    }
    
    private var visibleDesktops: [DesktopInfo] {
        desktopManager.desktops
    }

    private var selectedDesktop: DesktopInfo? {
        if let id = dashboardVM.selectedDesktopID,
           let match = visibleDesktops.first(where: { $0.id == id }) {
            return match
        }
        if let preferred = desktopManager.preferredCurrentDesktop(),
           visibleDesktops.contains(where: { $0.id == preferred.id }) {
            return preferred
        }
        return visibleDesktops.first(where: \.isCurrent) ?? visibleDesktops.first
    }

    private var selectedDesktopPosition: Int? {
        guard let selectedDesktop else { return nil }
        return desktopManager.desktops.firstIndex(where: { $0.id == selectedDesktop.id })
    }

    /// Saved layout under the mouse in the sidebar; the stage previews its
    /// saved window sizes while non-nil.
    private var hoveredPreviewSlot: LayoutSlot? {
        guard let id = dashboardVM.hoveredSavedSlotID else { return nil }
        return slotManager.slots.first { $0.id == id && !$0.isEmpty }
    }

    /// Targeting, snapping, saving, and recalling all need the Accessibility
    /// permission; those controls stay visible but disabled until granted.
    private var accessibilityEnabled: Bool { accessibilityManager.isTrusted }
    private var visibleTarget: TargetWindowDetails? {
        windowManager.targetWindowDetails
    }

    private var snapEnabled: Bool { accessibilityEnabled && visibleTarget?.isOnCurrentSpace == true }

    private var filteredSlots: [LayoutSlot] {
        let query = dashboardVM.slotSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedSlots = slotManager.slots.filter { !$0.isEmpty }
        return savedSlots.filter {
            dashboardVM.matchesSlotSearch($0, query: query)
                && dashboardVM.matchesSlotDisplayFilter($0, value: dashboardVM.selectedSlotDisplayFilter)
        }
    }
    
    private var allDesktopWindows: [(window: DesktopWindow, spaceOrdinal: Int, displayBounds: CGRect)] {
        visibleDesktops.flatMap { desktop in
            desktop.windows.map { (window: $0, spaceOrdinal: desktop.index + 1, displayBounds: desktop.displayBounds) }
        }
    }
    
    private var filteredFilmWindows: [(window: DesktopWindow, spaceOrdinal: Int, displayBounds: CGRect)] {
        if dashboardVM.filmRollSelectedOnly, let selected = selectedDesktop {
            return selected.windows.map { (window: $0, spaceOrdinal: selected.index + 1, displayBounds: selected.displayBounds) }
        }
        return allDesktopWindows
    }
    
    /// The appearance the app currently renders with, read straight from
    /// AppKit. SwiftUI's own `colorScheme` environment can stay stale while
    /// the window is not key, so every color decision goes through this
    /// value, which is re-injected into the tree on appearance changes.
    private var colorScheme: ColorScheme {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? .dark
            : .light
    }

    public var body: some View {
        dashboardRoot
            .environment(\.colorScheme, colorScheme)
            // Rebuild and re-inject the appearance when the system changes;
            // a window that is not key otherwise keeps the colors it
            // rendered with until it becomes key again.
            .id(appearanceWatcher.appearanceChangeCount)
            .alert(
                localizationManager.localizedString("transfer.title", default: "Layout transfer"),
                isPresented: Binding(
                    get: { layoutTransferStatus != nil },
                    set: { if !$0 { layoutTransferStatus = nil } }
                )
            ) {
                Button(localizationManager.localizedString("common.ok", default: "OK"), role: .cancel) {}
            } message: {
                Text(layoutTransferStatus ?? "")
            }
    }

    private var dashboardRoot: some View {
        HStack(spacing: 0) {
            sidebarView
                .frame(width: 300)
                .background(VisualEffectView(material: .sidebar, blendingMode: .behindWindow))

            Rectangle()
                .fill(Color.slotnrBorder(colorScheme))
                .frame(width: 1)
            
            mainContentView
                .background(Color.slotnrMainBg(colorScheme))
        }
        .preferredColorScheme(
            settings.theme == .system ? nil :
                (settings.theme == .dark ? .dark : .light)
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            systemDragTiling = WindowManager.enabledSystemDragTiling()
            accessibilityManager.checkPermission()
            windowManager.refreshTargetWindow()
            if selectedDesignerLayoutID == nil {
                selectedDesignerLayoutID = designerManager.configuration.layouts.first?.id
            }
            if dashboardVM.selectedDesktopID == nil {
                dashboardVM.selectedDesktopID = desktopManager.preferredCurrentDesktop()?.id
                    ?? desktopManager.desktops.first?.id
            }
            dashboardVM.previousCurrentSpaceIDs = Set(
                desktopManager.desktops.filter { $0.isCurrent }.map { $0.id }
            )
            pinFilmWindowToTarget(windowManager.targetWindowDetails)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            systemDragTiling = WindowManager.enabledSystemDragTiling()
        }
        .onChange(of: desktopManager.desktops) { newDesktops in
            resyncDesktopSelection(with: newDesktops)
        }
        .onChange(of: designerManager.designerEnabled) { enabled in
            if !enabled && dashboardVM.selectedTab == .designer {
                dashboardVM.selectedTab = .workspaces
            }
        }
        .onChange(of: accessibilityEnabled) { granted in
            if !granted && dashboardVM.selectedTab == .designer {
                dashboardVM.selectedTab = .workspaces
            }
        }
        .onChange(of: designerManager.configuration) { configuration in
            if !configuration.layouts.contains(where: { $0.id == selectedDesignerLayoutID }) {
                selectedDesignerLayoutID = configuration.layouts.first?.id
            }
        }
        .onChange(of: windowManager.targetWindowDetails) { details in
            pinFilmWindowToTarget(details)
        }
        .onChange(of: windowManager.targetWindowDetails?.lastZone) { zone in
            if let zone {
                dashboardVM.stageSnapZone = zone
            }
        }
        .onChange(of: accessibilityManager.isOnboardingPresented) { presented in
            // Drop any in-flight hover highlight when the popup opens, so the
            // dimmed, unavailable dashboard never shows a stale hover state.
            if presented {
                dashboardVM.hoveredSavedSlotID = nil
                dashboardVM.hoveredSnapZone = nil
                dashboardVM.hoveredDesignerZoneID = nil
                dashboardVM.hoveredDesignerZonePreviewRect = nil
                dashboardVM.hoveredCardZone = nil
                hoveredSlotDisplayTag = nil
            }
        }
    }
    
    // MARK: - Shared Scroll Theme

    /// Maps the user-facing scroll setting to the track's visual style, so
    /// both styles share the exact same geometry.
    private var scrollTrackStyle: ScrollTrackStyle {
        settings.scrollType == .native ? .solid : .dashed
    }

    /// Wraps scrollable content in a scroll view styled by the current
    /// scroll type. The native indicators are always hidden and the shared
    /// track is drawn on top, so both styles occupy the exact same geometry
    /// and the cards never shift between them.
    private func themedScrollView<Content: View>(
        axis: ScrollAxis,
        scrollOffset: Binding<CGFloat>,
        seekRequest: ScrollSeekRequest?,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let reader = ScrollPositionReader(
            axis: axis,
            hidesNativeScrollers: true,
            scrollOffset: scrollOffset,
            seekRequest: seekRequest
        )
        return Group {
            switch axis {
            case .vertical:
                ScrollView(.vertical, showsIndicators: false) {
                    content()
                        .background(reader)
                }
            case .horizontal:
                ScrollView(.horizontal, showsIndicators: false) {
                    content()
                        .background(reader)
                }
            }
        }
    }

    // MARK: - Left Sidebar
    
    private var sidebarView: some View {
        VStack(alignment: .leading, spacing: 14) {
            // App Identity Header
            HStack(spacing: 10) {
                SlotnrLogoMark(size: 36)
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(localizationManager.localizedString("about.appName", default: "Slotnr"))
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(.primary)
                    Text(localizationManager.localizedString("about.tagline", default: "Slot and Recall"))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 4)
            
            if dashboardVM.selectedTab == .settings {
                settingsSectionsSidebar
            } else if dashboardVM.selectedTab == .designer {
                designerLayoutsSidebar
            } else if dashboardVM.selectedTab == .metrics {
                metricsAppsSidebar
            } else {
                savedLayoutsSidebar
            }
            
            layoutTransferFooter
            // Accessibility Status Banner
            accessibilityFooterCard
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
    }
    
    /// Main settings headers shown in the left pane while the Settings tab is
    /// selected; tapping one renders that section in the right pane.
    private var settingsSectionsSidebar: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(localizationManager.localizedString("sidebar.settingsHeading", default: "Settings").uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.45)
                    .foregroundColor(.secondary)
                Spacer(minLength: 0)
            }

            sidebarSearchField(
                localizationManager.localizedString("sidebar.searchSettings", default: "Search settings…"),
                text: $settingsSearchText
            )

            if settingsSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(spacing: 3) {
                    ForEach(SettingsSection.allCases) { section in
                        settingsSectionButton(section)
                    }
                }
                Spacer(minLength: 10)
            } else {
                let groups = SettingsSearchCatalog.matchingGroups(
                    for: settingsSearchText,
                    isAvailable: { item in
                        if item.id == "custom-layouts-only" && !designerManager.designerEnabled {
                            return false
                        }
                        if item.id == "macos-window-tiling" {
                            if #available(macOS 15, *) { return true }
                            return false
                        }
                        return true
                    },
                    localizedText: { item in
                        [
                            localizationManager.localizedString(item.titleKey, default: item.defaultTitle),
                            item.subtitleKey.map {
                                localizationManager.localizedString($0, default: item.defaultSubtitle ?? "")
                            } ?? "",
                            localizationManager.localizedString(item.section.localizationKey, default: item.section.rawValue)
                        ]
                    }
                )

                if groups.isEmpty {
                    Text(localizationManager.localizedString(
                        "sidebar.noSettingsMatch",
                        default: "No settings match your search."
                    ))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 12)
                    Spacer(minLength: 10)
                } else {
                    settingsSearchResults(groups)
                }
            }
        }
    }

    private func settingsSearchResults(_ groups: [SettingsSearchGroup]) -> some View {
        GeometryReader { sidebarPane in
            ZStack(alignment: .trailing) {
                themedScrollView(
                    axis: .vertical,
                    scrollOffset: $settingsScrollOffset,
                    seekRequest: settingsSeekRequest
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(groups) { group in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(localizationManager.localizedString(
                                    group.section.localizationKey,
                                    default: group.section.rawValue
                                ).uppercased())
                                .font(.system(size: 9, weight: .bold))
                                .tracking(0.35)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.top, 4)

                                ForEach(group.items) { item in
                                    settingsSearchResultButton(item)
                                }
                            }
                        }
                    }
                    .padding(.trailing, 18)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                        settingsContentHeight = $0
                    }
                }

                if settingsContentHeight - sidebarPane.size.height > 1 {
                    ScrollTrackView(
                        style: scrollTrackStyle,
                        scrollOffset: settingsScrollOffset,
                        viewport: sidebarPane.size.height,
                        content: settingsContentHeight
                    ) { fraction in
                        settingsSeekRequest = ScrollSeekRequest.fraction(fraction)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func settingsSearchResultButton(_ item: SettingsSearchItem) -> some View {
        Button {
            dashboardVM.selectedSettingsSection = item.section
            settingsSearchText = ""
        } label: {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: item.section.iconName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.slotnrBlue)
                    .frame(width: 18)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(localizationManager.localizedString(item.titleKey, default: item.defaultTitle))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                    if let subtitleKey = item.subtitleKey {
                        Text(localizationManager.localizedString(
                            subtitleKey,
                            default: item.defaultSubtitle ?? ""
                        ))
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func settingsSectionButton(_ section: SettingsSection) -> some View {
        let isSelected = dashboardVM.selectedSettingsSection == section
        return Button {
            dashboardVM.selectedSettingsSection = section
        } label: {
            HStack(spacing: 9) {
                Image(systemName: section.iconName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(isSelected ? .white : .slotnrBlue)
                    .frame(width: 18)
                
                Text(localizationManager.localizedString(section.localizationKey, default: section.rawValue))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(isSelected ? .white : .primary)
                    .lineLimit(1)
                
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7.5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.slotnrBlue : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var designerLayoutsSidebar: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(localizationManager.localizedString("designer.savedLayouts", default: "Saved layouts").uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.45)
                    .foregroundColor(.secondary)
                Text("\(designerManager.configuration.layouts.count)")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.slotnrSubtleSurface(colorScheme)))
                Spacer(minLength: 0)
            }

            if designerManager.configuration.layouts.isEmpty {
                Text(localizationManager.localizedString("designer.noSavedLayouts", default: "No saved layouts yet. Create one in Designer."))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 12)
                Spacer(minLength: 0)
            } else {
                sidebarSearchField(
                    localizationManager.localizedString("designer.searchLayouts", default: "Search layouts or displays…"),
                    text: $designerSearchText
                )
                let matches = filteredDesignerLayouts
                GeometryReader { sidebarPane in
                    ZStack(alignment: .trailing) {
                        themedScrollView(
                            axis: .vertical,
                            scrollOffset: $designerScrollOffset,
                            seekRequest: designerSeekRequest
                        ) {
                            LazyVStack(spacing: 7) {
                                if matches.isEmpty {
                                    Text(localizationManager.localizedString("designer.noLayoutsMatch", default: "No layouts match your search."))
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 12)
                                }
                                ForEach(matches, id: \.element.id) { index, layout in
                                    designerLayoutSidebarRow(layout, variant: index + 1)
                                }
                            }
                            .animation(reorderAnimation, value: matches.map(\.element.id))
                            .padding(.vertical, 1)
                            .padding(.leading, 1)
                            .padding(.trailing, 18)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                                designerContentHeight = $0
                            }
                        }

                        if !matches.isEmpty && designerContentHeight - sidebarPane.size.height > 1 {
                            ScrollTrackView(
                                style: scrollTrackStyle,
                                scrollOffset: designerScrollOffset,
                                viewport: sidebarPane.size.height,
                                content: designerContentHeight
                            ) { fraction in
                                designerSeekRequest = ScrollSeekRequest.fraction(fraction)
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .onAppear { designerDisplays = DesignerDisplayManager.connectedDisplays() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            designerDisplays = DesignerDisplayManager.connectedDisplays()
        }
    }

    private var filteredDesignerLayouts: [(offset: Int, element: DesignerLayout)] {
        let layouts = Array(designerManager.configuration.layouts.enumerated())
        let query = designerSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return layouts }
        return layouts.filter { _, layout in
            let displayNames = designerDisplays.filter { $0.matches(layout.resolution) }.map(\.name)
            let resolution = "\(layout.resolution.width) × \(layout.resolution.height)"
            return ([layout.name, resolution] + displayNames).contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    private var metricsAppsSidebar: some View {
        let items = metricsManager.items.filter {
            MetricsSearch.matches(name: $0.name, bundleID: $0.bundleID, query: metricsSearchText)
        }
        let running = items.filter { $0.app != nil }
        let stopped = items.filter { $0.app == nil }
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(localizationManager.localizedString("metrics.runningApps", default: "Running apps").uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.45)
                    .foregroundColor(.secondary)
                Text("\(metricsManager.apps.count)")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.slotnrSubtleSurface(colorScheme)))
                Spacer(minLength: 0)
            }

            sidebarSearchField(
                localizationManager.localizedString("metrics.search", default: "Search apps or bundle IDs…"),
                text: $metricsSearchText
            )

            GeometryReader { sidebarPane in
                ZStack(alignment: .trailing) {
                    themedScrollView(
                        axis: .vertical,
                        scrollOffset: $metricsScrollOffset,
                        seekRequest: metricsSeekRequest
                    ) {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            if items.isEmpty {
                                Text(localizationManager.localizedString("metrics.noMatches", default: "No apps match your search."))
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .padding(.vertical, 12)
                            }
                            ForEach(running) { metricsSidebarRow($0) }
                            if !stopped.isEmpty {
                                Text(localizationManager.localizedString("metrics.notRunning", default: "Not running").uppercased())
                                    .font(.system(size: 10, weight: .bold))
                                    .tracking(0.45)
                                    .foregroundColor(.secondary)
                                    .padding(.top, 8)
                                ForEach(stopped) { metricsSidebarRow($0) }
                            }
                        }
                        .padding(.vertical, 1)
                        .padding(.leading, 1)
                        .padding(.trailing, 18)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                            metricsContentHeight = $0
                        }
                    }

                    if metricsContentHeight - sidebarPane.size.height > 1 {
                        ScrollTrackView(
                            style: scrollTrackStyle,
                            scrollOffset: metricsScrollOffset,
                            viewport: sidebarPane.size.height,
                            content: metricsContentHeight
                        ) { fraction in
                            metricsSeekRequest = ScrollSeekRequest.fraction(fraction)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func metricsSidebarRow(_ item: MetricsItem) -> some View {
        let isSelected = metricsManager.selectedItem?.id == item.id
        return Button {
            metricsManager.selectedID = item.id
        } label: {
            HStack(spacing: 8) {
                if let icon = item.icon {
                    Image(nsImage: icon).resizable().frame(width: 24, height: 24)
                } else {
                    Image(systemName: "app.dashed")
                        .foregroundColor(.secondary)
                        .frame(width: 24, height: 24)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                    if let app = item.app {
                        Text(verbatim: "\(MetricsFormat.percent(app.usage.cpuPercent)) · \(MetricsFormat.memory(app.usage.memoryBytes.map { Double($0) }))")
                            .font(.system(size: 10).monospacedDigit())
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.slotnrBlue.opacity(0.16) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func sidebarSearchField(_ prompt: String, text: Binding<String>) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            TextField(prompt, text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
            if !text.wrappedValue.isEmpty {
                Button {
                    text.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 30)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.slotnrSubtleSurface(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
        )
    }

    private func designerLayoutSidebarRow(_ layout: DesignerLayout, variant: Int) -> some View {
        let isSelected = selectedDesignerLayoutID == layout.id
        let bounds = CGRect(x: 0, y: 0, width: layout.resolution.width, height: layout.resolution.height)
        let displayNames = designerDisplays.filter { $0.matches(layout.resolution) }.map(\.name)
        let resolution = localizationManager.localizedString("desktop.dimensionFormat", default: "%@ × %@",
                                                             layout.resolution.width, layout.resolution.height)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary.opacity(0.7))
                    .help(localizationManager.localizedString("workspace.dragToReorder", default: "Drag to reorder"))
                    .accessibilityHidden(true)
                MiniLayoutPreview(
                    frames: layout.zones.map { $0.frame(in: bounds) },
                    referenceBounds: bounds,
                    variant: variant,
                    cornerRadius: 5,
                    grayWindows: true
                )
                .frame(width: 40, height: 28)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(layout.name)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        if designerManager.drafts[layout.id] != nil {
                            Circle()
                                .fill(Color.orange)
                                .frame(width: 6, height: 6)
                                .accessibilityLabel(localizationManager.localizedString("designer.unsavedChanges", default: "Unsaved changes"))
                        }
                    }
                    Text(localizationManager.localizedString("slot.windowCount", default: "%@ windows", layout.zones.count))
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) { designerLayoutTags(displayNames + [resolution]) }
                VStack(alignment: .leading, spacing: 3) { designerLayoutTags(displayNames + [resolution]) }
            }
            .padding(.leading, 64)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.slotnrCardBg(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(isSelected ? Color.slotnrBlue : Color.slotnrBorder(colorScheme),
                        lineWidth: isSelected ? 1.5 : 1)
        )
        .contentShape(Rectangle())
        // Not a Button, which would swallow the drag.
        .onTapGesture { selectedDesignerLayoutID = layout.id }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { selectedDesignerLayoutID = layout.id }
        .draggable(layout.id.uuidString)
        .dropDestination(
            for: String.self,
            action: { draggedIDs, _ in
                dropTargetLayoutID = nil
                guard let draggedID = draggedIDs.first.flatMap(UUID.init(uuidString:)) else { return false }
                return withAnimation(reorderAnimation) {
                    designerManager.moveLayout(draggedID, to: layout.id)
                }
            },
            isTargeted: { isTargeted in
                if isTargeted {
                    dropTargetLayoutID = layout.id
                } else if dropTargetLayoutID == layout.id {
                    dropTargetLayoutID = nil
                }
            }
        )
        .scaleEffect(dropTargetLayoutID == layout.id ? 1.02 : 1)
        .animation(reorderAnimation, value: dropTargetLayoutID)
    }

    private func designerLayoutTags(_ titles: [String]) -> some View {
        ForEach(Array(titles.enumerated()), id: \.offset) { _, title in
            Text(title)
                .font(.system(size: 8.5, weight: .medium))
                .fixedSize()
                .foregroundColor(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.slotnrSubtleSurface(colorScheme)))
                .overlay(Capsule().stroke(Color.slotnrBorder(colorScheme), lineWidth: 1))
        }
    }

    private var savedLayoutsSidebar: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(localizationManager.localizedString("sidebar.savedSlots", default: "Saved Slots").uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.45)
                    .foregroundColor(.secondary)
                Text("\(filledSlotCount)")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.slotnrSubtleSurface(colorScheme)))
                Spacer(minLength: 0)
            }

            sidebarSearchField(
                localizationManager.localizedString("workspace.search", default: "Search slots, apps, or displays…"),
                text: $dashboardVM.slotSearchText
            )

            if let selectedDisplayFilter = dashboardVM.selectedSlotDisplayFilter {
                HStack(spacing: 5) {
                    Text(localizationManager.localizedString("workspace.filter", default: "Filter").uppercased())
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.secondary)
                    Button {
                        dashboardVM.selectedSlotDisplayFilter = nil
                    } label: {
                        HStack(spacing: 4) {
                            Text(selectedDisplayFilter)
                            Image(systemName: "xmark")
                                .font(.system(size: 7, weight: .bold))
                        }
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.slotnrBlue, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help(localizationManager.localizedString("workspace.clearFilter", default: "Clear display filter"))
                    Spacer(minLength: 0)
                }
            }

            GeometryReader { sidebarPane in
                ZStack(alignment: .trailing) {
                    themedScrollView(
                        axis: .vertical,
                        scrollOffset: $sidebarScrollOffset,
                        seekRequest: sidebarSeekRequest
                    ) {
                        LazyVStack(spacing: 7) {
                            if filteredSlots.isEmpty {
                                let hasFilters = !dashboardVM.slotSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    || dashboardVM.selectedSlotDisplayFilter != nil
                                Text(localizationManager.localizedString(
                                    hasFilters ? "workspace.noSlotsMatch" : "workspace.noSavedSlots",
                                    default: hasFilters ? "No slots match your filters." : "No saved slots yet. Save a desktop to add one."
                                ))
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 12)
                            } else {
                                ForEach(filteredSlots, id: \.reorderID) { slot in
                                    savedLayoutSidebarRow(slot)
                                }
                            }
                        }
                        .animation(reorderAnimation, value: filteredSlots.map(\.reorderID))
                        .padding(.vertical, 1)
                        .padding(.trailing, 18)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                            sidebarContentHeight = $0
                        }
                    }

                    if !filteredSlots.isEmpty && sidebarContentHeight - sidebarPane.size.height > 1 {
                        ScrollTrackView(
                            style: scrollTrackStyle,
                            scrollOffset: sidebarScrollOffset,
                            viewport: sidebarPane.size.height,
                            content: sidebarContentHeight
                        ) { fraction in
                            sidebarSeekRequest = ScrollSeekRequest.fraction(fraction)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func savedLayoutSidebarRow(_ slot: LayoutSlot) -> some View {
        let isHovered = dashboardVM.hoveredSavedSlotID == slot.id
        let isDropTarget = dropTargetSlotID == slot.id

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary.opacity(0.7))
                    .help(localizationManager.localizedString("workspace.dragToReorder", default: "Drag to reorder"))

                if !slot.isEmpty {
                    MiniLayoutPreview(
                        frames: slot.windows.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) },
                        referenceSize: slotReferenceSize(for: slot),
                        variant: slot.id,
                        cornerRadius: 5,
                        grayWindows: true,
                        windowLimit: settings.previewWindowLimit.rawValue
                    )
                    .frame(width: 40, height: 28)
                } else {
                    Text("\(slot.id)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.secondary)
                        .frame(width: 40, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                }

                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if slotManager.editingSlotId == slot.id {
                            TextField(localizationManager.localizedString("slot.name", default: "Slot name"), text: $slotManager.editingName, onCommit: {
                                slotManager.commitEditing()
                            })
                            .textFieldStyle(.plain)
                            .font(.system(size: 11, weight: .semibold))
                        } else {
                            Text(slot.displayName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .onTapGesture(count: 2) {
                                    slotManager.startEditing(slot: slot)
                                }
                        }
                    }
                    HStack(spacing: 4) {
                        if !slot.isEmpty {
                            ForEach(Array(slot.windows.prefix(3).enumerated()), id: \.offset) { _, window in
                                Image(nsImage: desktopManager.icon(bundleId: window.bundleId, appName: window.appName))
                                    .resizable()
                                    .frame(width: 13, height: 13)
                                    .cornerRadius(3)
                                    .help(window.appName)
                            }
                        }
                        Text(slot.isEmpty
                             ? localizationManager.localizedString("menu.emptyPreset", default: "Empty preset")
                             : localizationManager.localizedString("slot.windowCount", default: "%@ windows", slot.windows.count))
                            .font(.system(size: 9.5))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 2)

                VStack(alignment: .trailing, spacing: 4) {
                    Button {
                        if slot.isEmpty {
                            saveSelectedDesktop(to: slot)
                        } else {
                            slotManager.restoreLayout(from: slot.id)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: slot.isEmpty ? "square.and.arrow.down" : "bolt.fill")
                                .font(.system(size: 9, weight: .semibold))
                            Text(localizationManager.localizedString(slot.isEmpty ? "slot.save" : "slot.recall", default: slot.isEmpty ? "Save" : "Recall"))
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(slot.isEmpty ? .primary : .white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(slot.isEmpty ? Color.slotnrSubtleSurface(colorScheme) : Color.slotnrBlue)
                        )
                        .opacity(accessibilityEnabled ? 1 : 0.5)
                    }
                    .buttonStyle(.plain)
                    .disabled(!accessibilityEnabled)
                    .help(slot.isEmpty
                          ? localizationManager.localizedString("slot.saveHelp", default: "Save selected desktop to Slot %@", slot.id)
                          : slot.id <= SlotManager.quickShortcutSlotCount
                              ? localizationManager.localizedString("slot.recallHelpShortcut", default: "Recall Slot %@ (%@)", slot.id, "\(settings.recallShortcutModifiers.compactSymbols)\(slot.id)")
                              : localizationManager.localizedString("slot.recallHelp", default: "Recall Slot %@", slot.id))

                    if slot.id <= SlotManager.quickShortcutSlotCount {
                        MacKeycapBadge("\(settings.recallShortcutModifiers.compactSymbols)\(slot.id)", compact: true)
                    }
                }
            }

            if !slot.isEmpty && !slot.displaySummary.isEmpty {
                displayFilterTags(for: slot)
                    .padding(.leading, 64)
            }

            if isHovered {
                VStack(alignment: .leading, spacing: 5) {
                    Divider()
                    HStack(spacing: 6) {
                        Label(slot.formattedDate, systemImage: "clock")
                        Spacer(minLength: 4)
                        if let width = slot.screenWidth, let height = slot.screenHeight {
                            Text(localizationManager.localizedString("desktop.dimensionFormat", default: "%@ × %@", Int(width), Int(height)))
                        }
                    }
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                    ForEach(Array(slot.windows.enumerated()), id: \.offset) { _, window in
                        HStack(spacing: 5) {
                            Image(systemName: "macwindow")
                                .font(.system(size: 8))
                                .foregroundColor(.secondary)
                            Text(window.appName)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(.primary)
                            if !window.windowTitle.isEmpty && window.windowTitle != window.appName {
                                Text(window.windowTitle)
                                    .font(.system(size: 9))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.leading, 48)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.slotnrCardBg(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
        )
        .overlay(alignment: .top) {
            if isDropTarget {
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.42) : Color.black.opacity(0.32))
                        .frame(height: 3)
                    Circle()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.75) : Color.black.opacity(0.50))
                        .frame(width: 5, height: 5)
                        .offset(x: -2)
                    Circle()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.75) : Color.black.opacity(0.50))
                        .frame(width: 5, height: 5)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .offset(x: 2)
                }
                .padding(.horizontal, 6)
                .offset(y: -9)
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .scaleEffect(isDropTarget ? 1.012 : 1)
        .shadow(
            color: isDropTarget
                ? Color.black.opacity(colorScheme == .dark ? 0.26 : 0.12)
                : Color.clear,
            radius: isDropTarget ? 5 : 0,
            x: 0,
            y: isDropTarget ? 2 : 0
        )
        .contextMenu {
            Button(localizationManager.localizedString("slot.renameSlot", default: "Rename Slot")) {
                slotManager.startEditing(slot: slot)
            }
            Button(localizationManager.localizedString(
                slot.isEmpty ? "slot.saveSelected" : "slot.overwriteSelected",
                default: slot.isEmpty ? "Save Selected Desktop" : "Overwrite with Selected Desktop"
            )) {
                saveSelectedDesktop(to: slot)
            }
            if !slot.isEmpty {
                Button(localizationManager.localizedString("slot.recallSlot", default: "Recall Slot")) {
                    slotManager.restoreLayout(from: slot.id)
                }
                Button(localizationManager.localizedString("slot.clearSlot", default: "Clear Slot"), role: .destructive) {
                    slotManager.clearSlot(slotId: slot.id)
                }
            }
        }
        .draggable(String(slot.id))
        .dropDestination(
            for: String.self,
            action: { draggedIDs, _ in
                defer {
                    if dropTargetSlotID == slot.id {
                        dropTargetSlotID = nil
                    }
                }
                guard let draggedID = draggedIDs.first.flatMap(Int.init) else { return false }
                return withAnimation(reorderAnimation) {
                    slotManager.moveSlot(id: draggedID, before: slot.id)
                }
            },
            isTargeted: { isTargeted in
                withAnimation(reorderAnimation) {
                    if isTargeted {
                        dropTargetSlotID = slot.id
                    } else if dropTargetSlotID == slot.id {
                        dropTargetSlotID = nil
                    }
                }
            }
        )
        .onHover { hovering in
            guard !accessibilityManager.isOnboardingPresented else { return }
            withAnimation(.easeInOut(duration: 0.18)) {
                if hovering {
                    dashboardVM.hoveredSavedSlotID = slot.id
                } else if dashboardVM.hoveredSavedSlotID == slot.id {
                    dashboardVM.hoveredSavedSlotID = nil
                }
            }
        }
        .padding(.top, dropTargetSlotID == slot.id ? 7 : 0)
    }

    private func slotReferenceSize(for slot: LayoutSlot) -> CGSize? {
        guard let width = slot.screenWidth, let height = slot.screenHeight,
              width > 100, height > 100 else { return nil }
        return CGSize(width: width, height: height)
    }

    private func displayFilterTags(for slot: LayoutSlot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let displays = slot.displays, !displays.isEmpty {
                ForEach(displays.sorted { $0.displayIndex < $1.displayIndex }) { display in
                    let name = display.name.isEmpty
                        ? localizationManager.localizedString("display.nameFormat", default: "Display %@", display.displayIndex + 1)
                        : display.name
                    let resolution = "\(Int(display.width)) × \(Int(display.height))"
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 4) {
                            displayFilterTag(name, query: name, slotID: slot.id)
                            displayFilterTag(resolution, query: resolution, slotID: slot.id)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            displayFilterTag(name, query: name, slotID: slot.id)
                            displayFilterTag(resolution, query: resolution, slotID: slot.id)
                        }
                    }
                }
            } else if let width = slot.screenWidth, let height = slot.screenHeight {
                let resolution = "\(Int(width)) × \(Int(height))"
                displayFilterTag(resolution, query: resolution, slotID: slot.id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func displayFilterTag(_ title: String, query: String, slotID: Int) -> some View {
        let isSelected = dashboardVM.selectedSlotDisplayFilter == query
        let hoverID = "\(slotID):\(query)"
        let isHovered = hoveredSlotDisplayTag == hoverID
        return Button {
            dashboardVM.selectedSlotDisplayFilter = isSelected ? nil : query
        } label: {
            Text(title)
                .font(.system(size: 8.5, weight: .medium))
                .fixedSize()
                .foregroundColor(isSelected ? .white : (isHovered ? .slotnrBlue : .secondary))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(
                            isSelected
                                ? Color.slotnrBlue
                                : (isHovered
                                    ? Color.slotnrBlue.opacity(colorScheme == .dark ? 0.20 : 0.10)
                                    : Color.slotnrSubtleSurface(colorScheme))
                        )
                )
                .overlay(
                    Capsule()
                        .stroke(
                            isSelected
                                ? Color.slotnrBlue
                                : (isHovered ? Color.slotnrBlue.opacity(0.65) : Color.slotnrBorder(colorScheme)),
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            guard !accessibilityManager.isOnboardingPresented else { return }
            withAnimation(.easeOut(duration: 0.12)) {
                if hovering {
                    hoveredSlotDisplayTag = hoverID
                } else if hoveredSlotDisplayTag == hoverID {
                    hoveredSlotDisplayTag = nil
                }
            }
        }
        .help(localizationManager.localizedString(
            isSelected ? "slot.clearFilterHelp" : "slot.filterBy",
            default: isSelected ? "Clear filter: %@" : "Filter slots by %@",
            title
        ))
    }

    private func saveSelectedDesktop(to slot: LayoutSlot) {
        if let desktop = selectedDesktop, !desktop.isEmpty {
            desktopManager.saveDesktop(desktop, toSlotId: slot.id)
        } else {
            slotManager.saveCurrentLayout(to: slot.id)
        }
    }

    private func saveSelectedDesktopAsNewLayout() {
        guard let slotID = slotManager.nextSlotID() else {
            HUDOverlay.shared.show(
                message: localizationManager.localizedString("hud.cannotCreateWorkspace", default: "Unable to create another workspace"),
                icon: "exclamationmark.triangle"
            )
            return
        }
        if let desktop = selectedDesktop, !desktop.isEmpty {
            desktopManager.saveDesktop(desktop, toSlotId: slotID)
        } else {
            slotManager.saveCurrentLayout(to: slotID)
        }
    }
    
    // MARK: - Target Window Inspector Card (Sidebar)
    
    private var targetWindowInspectorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(localizationManager.localizedString("target.header", default: "TARGET\nWINDOW"))
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.4)
                    .foregroundColor(.secondary)
                    .lineSpacing(1)
                
                Spacer()
                
                if let activeDesktop = desktopManager.preferredCurrentDesktop() ?? selectedDesktop {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.slotnrBlue)
                            .frame(width: 5.5, height: 5.5)
                        Text(activeDesktop.localizedDisplayName)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.slotnrBlue)
                            .lineLimit(1)
                    }
                }
            }
            
            HStack(spacing: 9) {
                if let target = visibleTarget {
                    Image(nsImage: desktopManager.icon(bundleId: target.bundleId, appName: target.appName))
                        .resizable()
                        .frame(width: 30, height: 30)
                        .cornerRadius(7)
                    
                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 4) {
                            Text(target.appName)
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                            
                            if target.isSnapped {
                                Button(action: {
                                    windowManager.restoreOriginalWindowSize()
                                }) {
                                    Text(localizationManager.localizedString("common.undo", default: "Undo"))
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(.slotnrBlue)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Color.slotnrBlue.opacity(0.12))
                                        .cornerRadius(4)
                                }
                                .buttonStyle(.plain)
                                .disabled(!snapEnabled)
                            }
                        }
                        
                        Text(target.title.isEmpty
                             ? localizationManager.localizedString("target.activeWindow", default: "Active Window")
                             : target.title)
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        
                        Text(localizationManager.localizedString("desktop.dimensionFormat", default: "%@ × %@", Int(target.frame.width), Int(target.frame.height)))
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary.opacity(0.85))
                    }
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.slotnrBlue.opacity(0.12))
                        Image(systemName: "macwindow")
                            .font(.system(size: 14))
                            .foregroundColor(.slotnrBlue)
                    }
                    .frame(width: 30, height: 30)
                    
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(localizationManager.localizedString("target.noWindows", default: "No Target Window"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.primary)
                        Text(localizationManager.localizedString("target.clickToSnap", default: "Click any app window"))
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            // 4 Quick Snap Mini Buttons
            HStack(spacing: 6) {
                miniInspectorSnapButton(
                    zone: .leftHalf,
                    help: localizationManager.localizedString("target.snapLeftHalfHelp", default: "Snap Left Half (%@)", "\(settings.windowShortcutModifiers.compactSymbols)←")
                )
                miniInspectorSnapButton(
                    zone: .rightHalf,
                    help: localizationManager.localizedString("target.snapRightHalfHelp", default: "Snap Right Half (%@)", "\(settings.windowShortcutModifiers.compactSymbols)→")
                )
                miniInspectorSnapButton(
                    zone: .center,
                    help: localizationManager.localizedString("target.centerWindowHelp", default: "Center Window (%@)", "\(settings.windowShortcutModifiers.compactSymbols)C")
                )
                miniInspectorSnapButton(
                    zone: .maximize,
                    help: localizationManager.localizedString("target.maximizeWindowHelp", default: "Maximize Window (%@)", "\(settings.windowShortcutModifiers.compactSymbols)↩")
                )
            }
            .opacity(snapEnabled ? 1 : 0.45)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.slotnrCardBg(colorScheme).opacity(colorScheme == .dark ? 0.65 : 0.88))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
        )
    }
    
    private func miniInspectorSnapButton(zone: SnapZone, help: String) -> some View {
        Button(action: {
            windowManager.snapActiveWindow(to: zone)
        }) {
            SnapZoneDiagram(
                zone: zone,
                width: 16,
                height: 12,
                isActive: visibleTarget?.lastZone == zone
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.slotnrSubtleSurface(colorScheme))
            )
        }
        .buttonStyle(.plain)
        .disabled(!snapEnabled)
        .help(help)
    }
    
    // MARK: - Accessibility Footer Card

    @ViewBuilder
    private var layoutTransferFooter: some View {
        if settings.layoutTransferEnabled {
        if dashboardVM.selectedTab == .designer {
            HStack(spacing: 6) {
                Menu {
                    Button(localizationManager.localizedString("transfer.exportSelectedTemplate", default: "Export selected")) {
                        exportDesignerLayouts(ids: selectedDesignerLayoutID.map { Set([$0]) })
                    }
                    Button(localizationManager.localizedString("transfer.exportAllTemplates", default: "Export all")) {
                        exportDesignerLayouts(ids: nil)
                    }
                } label: {
                    Label(localizationManager.localizedString("transfer.exportTemplates", default: "Export"), systemImage: "square.and.arrow.up")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                }
                .disabled(designerManager.configuration.layouts.isEmpty)
                .buttonStyle(.plain)

                Button {
                    importDesignerLayouts()
                } label: {
                    Label(localizationManager.localizedString("transfer.importTemplates", default: "Import"), systemImage: "square.and.arrow.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                }
                .buttonStyle(.plain)
            }
        } else if dashboardVM.selectedTab == .workspaces {
            HStack(spacing: 6) {
                Button {
                    exportWorkspaceLayouts()
                } label: {
                    Label(localizationManager.localizedString("transfer.exportWorkspaces", default: "Export"), systemImage: "square.and.arrow.up")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                }
                .disabled(slotManager.slots.filter { !$0.isEmpty }.isEmpty)
                .buttonStyle(.plain)

                Button {
                    importWorkspaceLayouts()
                } label: {
                    Label(localizationManager.localizedString("transfer.importWorkspaces", default: "Import"), systemImage: "square.and.arrow.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        }
    }
    
    private var accessibilityFooterCard: some View {
        Group {
            if accessibilityManager.isTrusted {
                Button(action: {
                    accessibilityManager.openAccessibilitySettings()
                }) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(localizationManager.localizedString("accessibility.active", default: "Accessibility Active"))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(colorScheme == .dark ? .green : Color(red: 0.08, green: 0.45, blue: 0.18))
                            Text(localizationManager.localizedString("accessibility.ready", default: "Window snapping ready · Click to manage"))
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(colorScheme == .dark ? .green : Color(red: 0.08, green: 0.45, blue: 0.18).opacity(0.8))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.green.opacity(colorScheme == .dark ? 0.14 : 0.12))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.green.opacity(0.32), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(localizationManager.localizedString(
                    "accessibility.manageHelp",
                    default: "Manage Slotnr in System Settings → Privacy & Security → System & App Protection Override (re-enable or revoke access; on earlier macOS versions this is listed under Device Control and Data Access)."
                ))
            } else {
                Button(action: {
                    accessibilityManager.requestPermission()
                }) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 8, height: 8)
                        
                        VStack(alignment: .leading, spacing: 1) {
                            Text(localizationManager.localizedString("accessibility.grant", default: "Grant Accessibility"))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(colorScheme == .dark ? .orange : Color(red: 0.68, green: 0.34, blue: 0.02))
                            Text(localizationManager.localizedString("accessibility.enableHelp", default: "Enable Slotnr in System Settings"))
                                .font(.system(size: 10))
                                .foregroundColor(colorScheme == .dark ? .orange.opacity(0.8) : Color(red: 0.68, green: 0.34, blue: 0.02).opacity(0.8))
                                .lineLimit(1)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.orange)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.orange.opacity(colorScheme == .dark ? 0.16 : 0.12))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.orange.opacity(0.32), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help(localizationManager.localizedString(
                    "accessibility.enableHelpFull",
                    default: "Turn on Slotnr in System Settings → Privacy & Security → System & App Protection Override (on earlier macOS versions this is listed under Device Control and Data Access).\n\nBuild path: %@",
                    Bundle.main.bundlePath
                ))
            }
        }
    }
    
    // MARK: - Main Content Area
    
    private var mainContentView: some View {
        VStack(spacing: 0) {
            topToolbar

            Rectangle()
                .fill(Color.slotnrBorder(colorScheme))
                .frame(height: 1)

            GeometryReader { mainPane in
                ZStack(alignment: .trailing) {
                    themedScrollView(
                        axis: .vertical,
                        scrollOffset: $mainScrollOffset,
                        seekRequest: mainSeekRequest
                    ) {
                        VStack(alignment: .leading, spacing: 20) {
                            switch dashboardVM.selectedTab {
                            case .workspaces:
                                workspacesTabContent(availableWidth: max(0, mainPane.size.width - 45))
                            case .designer:
                                DesignerView(selectedLayoutID: $selectedDesignerLayoutID,
                                             availableWidth: max(0, mainPane.size.width - 45),
                                             availableHeight: mainPane.size.height)
                            case .metrics:
                                MetricsView(manager: metricsManager, desktops: desktopManager.desktops,
                                            desktopsAvailable: desktopManager.isAvailable && accessibilityEnabled,
                                            accessibilityEnabled: accessibilityEnabled,
                                            availableWidth: max(0, mainPane.size.width - 45))
                            case .settings:
                                settingsSectionContent
                            }
                        }
                        .onChange(of: metricsManager.enabled) { enabled in
                            if !enabled && dashboardVM.selectedTab == .metrics {
                                dashboardVM.selectedTab = .workspaces
                            }
                        }
                        .padding(20)
                        .padding(.trailing, 5)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                            mainContentHeight = $0
                        }
                    }

                    if mainContentHeight - mainPane.size.height > 1 {
                        ScrollTrackView(
                            style: scrollTrackStyle,
                            scrollOffset: mainScrollOffset,
                            viewport: mainPane.size.height,
                            content: mainContentHeight
                        ) { fraction in
                            mainSeekRequest = ScrollSeekRequest.fraction(fraction)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
    
    private var topToolbar: some View {
        HStack(spacing: 8) {
            // The designer is available only when enabled in Settings.
            HStack(spacing: 2) {
                ForEach(DashboardTab.allCases.filter {
                    ($0 != .designer || designerManager.designerEnabled) && ($0 != .metrics || metricsManager.enabled)
                }) { tab in
                    toolbarTabButton(tab)
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.slotnrSubtleSurface(colorScheme))
            )

            if dashboardVM.selectedTab == .workspaces && showsBetaNotice {
                HStack(spacing: 4) {
                    Text(localizationManager.localizedString("common.beta", default: "Beta"))
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundColor(.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(colorScheme == .dark ? 0.16 : 0.12), in: Capsule())
                .accessibilityElement(children: .combine)
                .help(betaNoticeText)
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .frame(height: 52)
    }

    private func toolbarTabButton(_ tab: DashboardTab) -> some View {
        let isActive = dashboardVM.selectedTab == tab
        let isLocked = tab == .designer && !accessibilityEnabled
        return Button {
            dashboardVM.selectedTab = tab
        } label: {
            HStack(spacing: 5) {
                Image(systemName: tab.iconName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(isActive ? .primary : .secondary)
                Text(localizationManager.localizedString(tab.localizationKey, default: tab.rawValue))
                    .font(.system(size: 11.5, weight: isActive ? .semibold : .medium))
                    .foregroundColor(isActive ? .primary : .secondary)
            }
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isActive ? Color.slotnrCardBg(colorScheme) : Color.clear)
            )
            .shadow(color: isActive ? Color.black.opacity(0.06) : .clear, radius: 1, x: 0, y: 1)
            // Plain buttons ignore clicks on clear areas, such as an inactive tab's padding.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .opacity(isLocked ? 0.45 : 1)
        .help(isLocked ? localizationManager.localizedString("accessibility.grant", default: "Grant Accessibility") : "")
    }
    
    // MARK: - Tab 1: Workspaces & Live Spaces
    
    private func workspacesTabContent(availableWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            targetWindowsFilmRollSection
            if availableWidth >= 950 {
                HStack(alignment: .top, spacing: 14) {
                    workspaceSnapSection
                        .frame(maxWidth: .infinity)
                    activeDesktopStageSection
                        .frame(maxWidth: .infinity)
                }
            } else {
                workspaceSnapSection
                activeDesktopStageSection
            }
        }
    }
    
    private var activeDesktopStageSection: some View {
        let previewSlot = hoveredPreviewSlot
        let referenceSize = previewSlot.map { slotReferenceSize(for: $0) } ?? selectedDesktop?.displayBounds.size
        let fallbackSize = NSScreen.screens.first?.frame.size ?? NSScreen.main?.frame.size ?? CGSize(width: 1512, height: 982)
        let previewAspectRatio = dashboardVM.stagePreviewAspectRatio(referenceSize: referenceSize, fallbackSize: fallbackSize)
        let previewDimensions = dashboardVM.stagePreviewDimensions(referenceSize: referenceSize)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    if let slot = previewSlot {
                        HStack(spacing: 7) {
                            Circle()
                                .fill(Color.slotnrBlue)
                                .frame(width: 6, height: 6)
                            Text(slot.displayName)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                            Text(localizationManager.localizedString("slot.savedLayout", default: "Saved Layout"))
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Color.slotnrSubtleSurface(colorScheme))
                                .cornerRadius(99)
                        }
                        Text(localizationManager.localizedString(
                            "workspace.savedLayoutHint",
                            default: "%@ windows · Sizes as saved in this slot",
                            slot.windows.count
                        ))
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    } else {
                        HStack(spacing: 7) {
                            Circle()
                                .fill(selectedDesktop?.isCurrent == true ? Color.slotnrBlue : Color.green)
                                .frame(width: 6, height: 6)
                            Text(selectedDesktop.map(desktopPositionLabel) ?? localizationManager.localizedString("desktop.finding", default: "Finding desktops…"))
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                        }
                        Text(localizationManager.localizedString(
                            "workspace.targetHint",
                            default: "%@ windows · Click any window above to target",
                            selectedDesktop?.windows.count ?? 0
                        ))
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                }

                Spacer(minLength: 8)

                HStack(spacing: 7) {
                    if let slot = previewSlot {
                        Label(localizationManager.localizedString("workspace.previewSlot", default: "Preview Slot #%@", slot.id), systemImage: "eye")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.slotnrBlue)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color.slotnrBlue.opacity(colorScheme == .dark ? 0.18 : 0.10))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(Color.slotnrBlue.opacity(0.28), lineWidth: 1)
                            )
                            .accessibilityLabel(localizationManager.localizedString("workspace.previewA11y", default: "Preview of Slot %@", slot.id))
                            .help(localizationManager.localizedString("workspace.previewHelp", default: "Previewing Slot %@. Move the pointer off the slot to return to the active desktop.", slot.id))
                    } else {
                        Button(action: saveSelectedDesktopAsNewLayout) {
                            Label(localizationManager.localizedString("slot.add", default: "Slot"), systemImage: "plus")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(Color.slotnrBlue)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!accessibilityEnabled)
                        .opacity(accessibilityEnabled ? 1 : 0.45)
                        .help(localizationManager.localizedString("workspace.saveAsNew", default: "Save this desktop as a new slot"))
                    }
                }
            }

            HStack(spacing: 10) {
                Group {
                    if let slot = previewSlot {
                        MiniLayoutPreview(
                            frames: slot.windows.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) },
                            appIcons: slot.windows.map { desktopManager.icon(bundleId: $0.bundleId, appName: $0.appName) },
                            referenceSize: slotReferenceSize(for: slot),
                            variant: slot.id,
                            cornerRadius: 8,
                            windowLimit: settings.previewWindowLimit.rawValue
                        )
                    } else if let desktop = selectedDesktop {
                        MiniLayoutPreview(
                            frames: desktop.windows.map(\.frame),
                            appIcons: desktop.windows.map { desktopManager.icon(for: $0) },
                            desktopSurfaceIcon: desktop.hasFinderDesktopSurface
                                ? desktopManager.icon(bundleId: "com.apple.finder", appName: "Finder")
                                : nil,
                            highlightedWindowIndex: desktop.windows.firstIndex(where: isFilmWindowSelected),
                            referenceBounds: desktop.displayBounds,
                            previewZoneRect: dashboardVM.hoveredDesignerZonePreviewRect
                                ?? dashboardVM.hoveredSnapZone?.normalizedPreviewRect,
                            variant: desktop.index,
                            cornerRadius: 8,
                            frontToBackOrder: true,
                            windowLimit: settings.previewWindowLimit.rawValue,
                            showsLayers: settings.previewShowsLayers
                        )
                    } else {
                        ZStack {
                            Color.slotnrSubtleSurface(colorScheme)
                            Text(localizationManager.localizedString(
                                desktopManager.isAvailable ? "desktop.noAvailable" : "desktop.detectionUnavailable",
                                default: desktopManager.isAvailable ? "No desktop available" : "Desktop detection unavailable"
                            ))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                .aspectRatio(previewAspectRatio, contentMode: .fit)
                .overlay(alignment: .bottomTrailing) {
                    if let dimensions = previewDimensions {
                        Text(localizationManager.localizedString(
                            "desktop.dimensionFormat",
                            default: "%@ × %@",
                            dimensions.width,
                            dimensions.height
                        ))
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.75), in: Capsule())
                        .padding(7)
                        .allowsHitTesting(false)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(
                            Color.slotnrBorder(colorScheme),
                            lineWidth: previewSlot != nil ? 1.5 : 1
                        )
                )
            }
            .frame(maxWidth: .infinity)
            .frame(height: 214)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.slotnrCardBg(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
        )
    }

    private func desktopPositionLabel(_ desktop: DesktopInfo) -> String {
        let desktopLabel = localizationManager.localizedString(
            "desktop.positionFormat",
            default: "Desktop %@ of %@",
            desktop.index + 1,
            desktopManager.desktops.count
        )
        let displayLabel = localizationManager.localizedString(
            "display.nameFormat",
            default: "Display %@",
            desktop.displayIndex + 1
        )
        let displayName = desktop.monitorName.isEmpty ? displayLabel : "\(desktop.monitorName) · \(displayLabel)"
        return localizationManager.localizedString(
            "desktop.displayPositionFormat",
            default: "%1$@ — %2$@",
            displayName,
            desktopLabel
        )
    }
    
    private var targetWindowsFilmRollSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center) {
                    HStack(spacing: 8) {
                        Text(localizationManager.localizedString("target.title", default: "Select Target Window"))
                            .font(.system(size: 13.5, weight: .semibold))
                        
                        if !accessibilityEnabled {
                            Text(localizationManager.localizedString("accessibility.needs", default: "Needs Accessibility"))
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(.orange)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.15))
                                .cornerRadius(99)
                                .help(localizationManager.localizedString(
                                    "accessibility.targetHelp",
                                    default: "Enable Slotnr in System Settings → Privacy & Security → System & App Protection Override to target and snap windows."
                                ))
                        }
                        
                        Text(localizationManager.localizedString("target.windowsCount", default: "%@ Windows", filteredFilmWindows.count))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.slotnrSubtleSurface(colorScheme))
                            .cornerRadius(99)
                    }
                    
                    Spacer()
                    
                    HStack(spacing: 8) {
                        // This Desktop vs All Spaces segmented pill
                        HStack(spacing: 2) {
                            filterSegmentButton(title: localizationManager.localizedString("workspace.thisDesktop", default: "This Desktop"), active: dashboardVM.filmRollSelectedOnly) {
                                dashboardVM.filmRollSelectedOnly = true
                            }
                            filterSegmentButton(title: localizationManager.localizedString("workspace.allSpaces", default: "All Spaces"), active: !dashboardVM.filmRollSelectedOnly) {
                                dashboardVM.filmRollSelectedOnly = false
                            }
                        }
                        .padding(3)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.slotnrSubtleSurface(colorScheme))
                        )
                        
                        carouselStepButtons(
                            onPrev: {
                                filmSeekRequest = ScrollSeekRequest.step(-filmCardStep, duration: 0.5)
                            },
                            onNext: {
                                filmSeekRequest = ScrollSeekRequest.step(filmCardStep, duration: 0.5)
                            }
                        )
                    }
                }
                
                themedScrollView(
                    axis: .horizontal,
                    scrollOffset: $filmScrollOffset,
                    seekRequest: filmSeekRequest
                ) {
                    HStack(spacing: 10) {
                        if filteredFilmWindows.isEmpty {
                            Text(localizationManager.localizedString("workspace.noOpenWindows", default: "No open windows found on this Space."))
                                .font(.system(size: 11.5))
                                .foregroundColor(.secondary)
                                .padding(.vertical, 18)
                                .padding(.horizontal, 12)
                        } else {
                            ForEach(filteredFilmWindows, id: \.window.id) { item in
                                TargetWindowFilmCardView(
                                    window: item.window,
                                    spaceOrdinal: item.spaceOrdinal,
                                    displayBounds: item.displayBounds,
                                    isSelected: isFilmWindowSelected(item.window),
                                    onSelect: {
                                        selectTargetWindow(item.window)
                                    }
                                )
                                .id(item.window.id)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                    .disabled(!accessibilityEnabled)
                    .opacity(accessibilityEnabled ? 1 : 0.45)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: {
                        filmContentWidth = $0
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: {
                    filmViewportWidth = $0
                }

                if filmContentWidth - filmViewportWidth > 1 {
                    ScrollTrackView(
                        axis: .horizontal,
                        style: scrollTrackStyle,
                        scrollOffset: filmScrollOffset,
                        viewport: filmViewportWidth,
                        content: filmContentWidth
                    ) { fraction in
                        filmSeekRequest = ScrollSeekRequest.fraction(fraction)
                    }
                }
            }
        }
    }

    private func selectTargetWindow(_ window: DesktopWindow) {
        dashboardVM.selectedFilmWindowID = window.id
        desktopManager.selectTargetWindow(window)
        if let desktop = desktopManager.desktops.first(where: { $0.id == window.spaceID }) {
            dashboardVM.selectedDesktopID = desktop.id
            desktopManager.switchToDesktop(desktop)
            if AppDelegate.shared?.moveMainWindow(toSpaceID: desktop.id) == false {
                HUDOverlay.shared.show(
                    message: localizationManager.localizedString("hud.cannotMoveToSpace", default: "Unable to move Slotnr to the selected desktop"),
                    icon: "exclamationmark.triangle"
                )
            }
        }
    }

    /// Re-pins the selected desktop when the set of current spaces changes
    /// (e.g. the user switched desktops outside the app) so the film roll,
    /// target window, and stage preview follow the desktop they are on.
    private func resyncDesktopSelection(with desktops: [DesktopInfo]) {
        let selection: Int64?
        if settings.followSelectedWindow {
            selection = dashboardVM.resolvedSelectionID(
                in: desktops,
                pinnedID: dashboardVM.selectedDesktopID,
                previousCurrentIDs: dashboardVM.previousCurrentSpaceIDs,
                preferredCurrentID: desktopManager.preferredCurrentDesktop()?.id
            )
            if let selection, selection != dashboardVM.selectedDesktopID {
                dashboardVM.selectedDesktopID = selection
            }
        } else {
            selection = dashboardVM.selectedDesktopID
        }
        dashboardVM.previousCurrentSpaceIDs = Set(desktops.filter { $0.isCurrent }.map { $0.id })
    }

    /// Pins the film roll to the target window without ever moving the desktop
    /// selection. A passive target change (the frontmost app switching, or a
    /// space switch mutating `isOnCurrentSpace`) must not drag the desktop pin
    /// back to wherever the target window lives — that would fight the
    /// space-change re-anchoring and leave the roll stuck on the old desktop.
    /// Only an explicit user action (`selectTargetWindow`) or a space change
    /// (`resyncDesktopSelection`) may move the desktop pin.
    private func pinFilmWindowToTarget(_ target: TargetWindowDetails?) {
        guard let windowID = target?.windowID else { return }
        dashboardVM.selectedFilmWindowID = windowID
    }

    private func isFilmWindowSelected(_ w: DesktopWindow) -> Bool {
        if let selectedWindowID = dashboardVM.selectedFilmWindowID {
            return selectedWindowID == w.id
        }
        if let targetWindowID = windowManager.targetWindowDetails?.windowID {
            return targetWindowID == w.id
        }
        guard let target = windowManager.targetWindowDetails else {
            return false
        }
        guard target.bundleId == w.bundleId,
              target.title.isEmpty || w.windowName.isEmpty || target.title == w.windowName else {
            return false
        }

        let matchingWindows = filteredFilmWindows.filter { item in
            item.window.bundleId == target.bundleId
                && (target.title.isEmpty || item.window.windowName.isEmpty || target.title == item.window.windowName)
        }
        if matchingWindows.count == 1 {
            return matchingWindows[0].window.id == w.id
        }

        let tolerance: CGFloat = 8
        return abs(target.frame.minX - w.frame.minX) <= tolerance
            && abs(target.frame.minY - w.frame.minY) <= tolerance
            && abs(target.frame.width - w.frame.width) <= tolerance
            && abs(target.frame.height - w.frame.height) <= tolerance
    }

    /// The basic buttons stay while there is no custom layout to snap with.
    private var showsOnlyCustomLayouts: Bool {
        designerManager.usesCustomLayoutsOnly
    }

    private var basicSnapGrid: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8),
            spacing: 6
        ) {
            ForEach(SnapZone.allCases) { zone in
                Button {
                    windowManager.snapActiveWindow(to: zone)
                    dashboardVM.stageSnapZone = zone
                } label: {
                    SnapZoneDiagram(
                        zone: zone,
                        width: 23,
                        height: 15,
                        isActive: visibleTarget?.lastZone == zone
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.slotnrCardBg(colorScheme))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(
                                visibleTarget?.lastZone == zone
                                    ? Color.slotnrBlue.opacity(0.75)
                                    : Color.slotnrBorder(colorScheme),
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .disabled(!snapEnabled)
                .help(zone.title)
                .onHover { hovering in
                    guard !accessibilityManager.isOnboardingPresented else { return }
                    if hovering {
                        dashboardVM.hoveredSnapZone = zone
                        dashboardVM.hoveredDesignerZoneID = nil
                        dashboardVM.hoveredDesignerZonePreviewRect = nil
                    } else if dashboardVM.hoveredSnapZone == zone {
                        dashboardVM.hoveredSnapZone = nil
                    }
                }
            }

            restoreWindowButton
                .disabled(!snapEnabled)
        }
        .disabled(!accessibilityEnabled)
        .opacity(snapEnabled ? 1 : 0.45)
    }

    private var restoreWindowButton: some View {
        Button {
            windowManager.restoreOriginalWindowSize()
        } label: {
            Image(systemName: "arrow.uturn.backward")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.slotnrCardBg(colorScheme))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .help(localizationManager.localizedString("target.restoreHelp", default: "Restore original window size and position (%@)", "\(settings.windowShortcutModifiers.compactSymbols)↓"))
    }

    private var workspaceSnapSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Text(localizationManager.localizedString("menu.snapAndTile", default: "Snap & Tile Focused Window"))
                    .font(.system(size: 12.5, weight: .semibold))
                if let target = visibleTarget {
                    Text("\(target.appName) · \(localizationManager.localizedString("common.desktop", default: "Desktop")) \(selectedDesktop.map { $0.index + 1 } ?? 1)")
                        .font(.system(size: 10))
                        .foregroundColor(.slotnrBlue)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.slotnrBlue.opacity(colorScheme == .dark ? 0.18 : 0.10))
                        )
                }
                Spacer()
                Text(visibleTarget.map {
                    $0.isOnCurrentSpace
                        ? "Hover to preview · Click to snap"
                        : "Switch to target desktop to snap"
                } ?? "No target window")
                    .font(.system(size: 9.5))
                    .foregroundColor(.secondary)
            }

            if !showsOnlyCustomLayouts {
                basicSnapGrid
            }

            if designerManager.designerEnabled {
                Divider()
                HStack {
                    Text(localizationManager.localizedString("designer.savedLayouts", default: "Saved layouts"))
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    if showsOnlyCustomLayouts {
                        restoreWindowButton
                            .frame(width: 44)
                            .disabled(!snapEnabled)
                            .opacity(snapEnabled ? 1 : 0.45)
                    }
                }
                if designerManager.configuration.layouts.isEmpty {
                    Text(localizationManager.localizedString("designer.noSavedLayouts", default: "No saved layouts yet. Create one in Designer."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                DesignerSnapLayoutsView(
                    layouts: designerManager.configuration.layouts,
                    target: visibleTarget,
                    snapEnabled: snapEnabled,
                    onZoneHover: { zoneID, previewRect in
                        if let previewRect {
                            dashboardVM.hoveredSnapZone = nil
                            dashboardVM.hoveredDesignerZoneID = zoneID
                            dashboardVM.hoveredDesignerZonePreviewRect = previewRect
                        } else if dashboardVM.hoveredDesignerZoneID == zoneID {
                            dashboardVM.hoveredDesignerZoneID = nil
                            dashboardVM.hoveredDesignerZonePreviewRect = nil
                        }
                    }
                )
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.slotnrCardBg(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
        )
    }
    
    private func filterSegmentButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .medium))
                .foregroundColor(active ? .primary : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(active ? Color.slotnrCardBg(colorScheme) : Color.clear)
                )
                .shadow(color: active ? Color.black.opacity(0.06) : .clear, radius: 1, x: 0, y: 1)
        }
        .buttonStyle(.plain)
    }

    private func carouselStepButtons(
        onPrev: @escaping () -> Void,
        onNext: @escaping () -> Void,
        previousEnabled: Bool = true,
        nextEnabled: Bool = true
    ) -> some View {
        HStack(spacing: 4) {
            Button(action: onPrev) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.slotnrCardBg(colorScheme))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!previousEnabled)
            .opacity(previousEnabled ? 1 : 0.45)
            
            Button(action: onNext) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.slotnrCardBg(colorScheme))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!nextEnabled)
            .opacity(nextEnabled ? 1 : 0.45)
        }
    }
    
    // MARK: - Settings Sections
    
    /// The Settings pane renders only the section chosen in the left sidebar.
    @ViewBuilder
    private var settingsSectionContent: some View {
        switch dashboardVM.selectedSettingsSection {
        case .general:
            generalSettingsSection
        case .snapping:
            snappingSettingsSection
        case .recall:
            workspaceRecallSettingsSection
        case .shortcuts:
            shortcutsSettingsSection
        case .appearance:
            appearanceSettingsSection
        case .updates:
            updatesSettingsSection
        case .privacy:
            privacySettingsSection
        case .about:
            aboutSettingsSection
        }
    }
    
    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
            
            groupedCard(content: content)
        }
    }
    
    private func settingPercentRow(title: String, subtitle: String, value: Binding<Int>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Slider(value: Binding(
                get: { Double(value.wrappedValue) },
                set: { value.wrappedValue = Int(($0 / 5).rounded()) * 5 }
            ), in: 0...100)
            .frame(width: 110)
            .accessibilityLabel(Text(title))
            .accessibilityValue(Text(verbatim: "\(value.wrappedValue)%"))
            Text(verbatim: "\(value.wrappedValue)%")
                .font(.system(size: 11).monospacedDigit())
                .foregroundColor(.secondary)
                .frame(width: 36, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var generalSettingsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsSection(localizationManager.localizedString("sidebar.general", default: "General & Startup")) {
                settingToggleRow(
                    title: localizationManager.localizedString("general.launchAtLogin", default: "Launch Slotnr at login"),
                    subtitle: localizationManager.localizedString("general.launchAtLogin.subtitle", default: "Automatically start in the Menu Bar when you log into your Mac."),
                    isOn: Binding(
                        get: { viewModel.launchAtLogin },
                        set: { viewModel.toggleLaunchAtLogin($0) }
                    )
                )
                Divider().padding(.horizontal, 14)
                settingToggleRow(
                    title: localizationManager.localizedString("general.showInMenuBar", default: "Show Slotnr icon in Menu Bar"),
                    subtitle: localizationManager.localizedString("general.showInMenuBar.subtitle", default: "Quickly recall workspaces and snap windows without opening this window."),
                    isOn: Binding(
                        get: { settings.showMenuBarIcon },
                        set: { newValue in
                            settings.showMenuBarIcon = newValue
                            AppDelegate.shared?.setStatusItemVisible(newValue)
                        }
                    )
                )
                Divider().padding(.horizontal, 14)
                settingToggleRow(
                    title: localizationManager.localizedString("general.keepSnappingAfterQuit", default: "Keep snapping after Quit"),
                    subtitle: localizationManager.localizedString("general.keepSnappingAfterQuit.subtitle", default: "Quit closes the window and Dock icon but leaves Slotnr running. Use Quit Completely to stop it."),
                    isOn: Binding(
                        get: { settings.keepSnappingAfterQuit },
                        set: { newValue in
                            settings.keepSnappingAfterQuit = newValue
                            AppDelegate.shared?.setupMainMenu()
                        }
                    )
                )
                Divider().padding(.horizontal, 14)
                settingToggleRow(
                    title: localizationManager.localizedString("general.followSelectedWindow", default: "Follow selected window"),
                    subtitle: localizationManager.localizedString("general.followSelectedWindow.subtitle", default: "Move Slotnr to the desktop selected in the window list when switching apps or spaces."),
                    isOn: $settings.followSelectedWindow
                )
                Divider().padding(.horizontal, 14)
                settingToggleRow(
                    title: localizationManager.localizedString("metrics.enable", default: "Enable Metrics tab"),
                    subtitle: localizationManager.localizedString("metrics.enable.subtitle", default: "Show running app metrics in the dashboard."),
                    isOn: $metricsManager.enabled
                )
            }
            savedLayoutsSettingsSection
        }
    }

    private var savedLayoutsSettingsSection: some View {
        settingsSection(localizationManager.localizedString("settings.savedLayouts.title", default: "Saved Layouts")) {
            Text(localizationManager.localizedString(
                "settings.savedLayouts.subtitle",
                default: "Clear saved Workspace or Designer layouts without changing your other settings."
            ))
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.top, 10)

            Divider().padding(.horizontal, 14)
            clearSavedLayoutsRow(
                title: localizationManager.localizedString("settings.savedLayouts.workspace", default: "Workspace slots"),
                subtitle: localizationManager.localizedString("settings.savedLayouts.workspace.subtitle", default: "Remove all saved workspaces from the Workspace tab."),
                buttonTitle: localizationManager.localizedString("common.clear", default: "Clear"),
                isDisabled: slotManager.slots.filter { !$0.isEmpty }.isEmpty
            ) {
                pendingSavedLayoutClear = .workspaceSlots
            }

            Divider().padding(.horizontal, 14)
            clearSavedLayoutsRow(
                title: localizationManager.localizedString("settings.savedLayouts.designer", default: "Designer layouts"),
                subtitle: localizationManager.localizedString("settings.savedLayouts.designer.subtitle", default: "Remove all saved custom layouts from Designer."),
                buttonTitle: localizationManager.localizedString("common.clear", default: "Clear"),
                isDisabled: designerManager.configuration.layouts.isEmpty || !designerManager.isWritable
            ) {
                pendingSavedLayoutClear = .designerLayouts
            }
        }
        .confirmationDialog(
            localizationManager.localizedString("settings.savedLayouts.confirm.title", default: "Clear saved layouts?"),
            isPresented: Binding(
                get: { pendingSavedLayoutClear != nil },
                set: { if !$0 { pendingSavedLayoutClear = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(localizationManager.localizedString("common.clear", default: "Clear"), role: .destructive) {
                switch pendingSavedLayoutClear {
                case .some(.workspaceSlots):
                    slotManager.clearAllSlots()
                    dashboardVM.slotSearchText = ""
                    dashboardVM.selectedSlotDisplayFilter = nil
                case .some(.designerLayouts):
                    if !designerManager.clearAllLayouts() {
                        savedLayoutClearError = designerManager.error?.localizedDescription
                            ?? localizationManager.localizedString(
                                "settings.savedLayouts.clearFailed",
                                default: "Slotnr could not clear the saved Designer layouts."
                            )
                    }
                case nil:
                    break
                }
                pendingSavedLayoutClear = nil
            }
            Button(localizationManager.localizedString("common.cancel", default: "Cancel"), role: .cancel) {
                pendingSavedLayoutClear = nil
            }
        } message: {
            switch pendingSavedLayoutClear {
            case .some(.workspaceSlots):
                Text(localizationManager.localizedString(
                    "settings.savedLayouts.confirm.workspace",
                    default: "All saved workspace slots will be permanently deleted."
                ))
            case .some(.designerLayouts):
                Text(localizationManager.localizedString(
                    "settings.savedLayouts.confirm.designer",
                    default: "All saved Designer layouts will be permanently deleted."
                ))
            case nil:
                EmptyView()
            }
        }
        .alert(
            localizationManager.localizedString("settings.savedLayouts.error.title", default: "Couldn’t clear saved layouts"),
            isPresented: Binding(
                get: { savedLayoutClearError != nil },
                set: { if !$0 { savedLayoutClearError = nil } }
            )
        ) {
            Button(localizationManager.localizedString("common.ok", default: "OK"), role: .cancel) {
                savedLayoutClearError = nil
            }
        } message: {
            Text(savedLayoutClearError ?? "")
        }
    }

    private func clearSavedLayoutsRow(
        title: String,
        subtitle: String,
        buttonTitle: String,
        isDisabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button(role: .destructive, action: action) {
                Text(buttonTitle)
            }
            .disabled(isDisabled)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var snappingSettingsSection: some View {
        settingsSection(localizationManager.localizedString("sidebar.snapping", default: "Snapping & Layouts")) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizationManager.localizedString("workspace.gapPadding", default: "Window Gap Padding"))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(localizationManager.localizedString("workspace.gapPadding.subtitle", default: "Leave clean breathing room between snapped windows."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Picker("", selection: $settings.windowGapPadding) {
                    ForEach(WindowGapPadding.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                .labelsHidden()
                .frame(width: 145)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            Divider().padding(.horizontal, 14)
            settingToggleRow(
                title: localizationManager.localizedString("workspace.dragSnap", default: "Drag to snap"),
                subtitle: systemDragTilingEnabled
                    ? localizationManager.localizedString("workspace.dragSnap.blocked", default: "Turn off macOS drag tiling to use Drag to snap.")
                    : localizationManager.localizedString("workspace.dragSnap.subtitle", default: "Hold the chosen keys while dragging to show layouts."),
                isOn: Binding(
                    get: { settings.dragSnappingEnabled && !systemDragTilingEnabled },
                    set: { settings.dragSnappingEnabled = $0 }
                )
            )
            .disabled(systemDragTilingEnabled)
            if #available(macOS 15, *) {
                systemTilingPanel
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
            }
            Divider().padding(.horizontal, 14)
            settingPercentRow(
                title: localizationManager.localizedString("workspace.dragSnap.screenBlur", default: "Overlay screen blur"),
                subtitle: localizationManager.localizedString("workspace.dragSnap.screenBlur.subtitle", default: "Blur behind the drag overlay. 0% is fully transparent."),
                value: $settings.dragScreenBlur
            )
            Divider().padding(.horizontal, 14)
            settingPercentRow(
                title: localizationManager.localizedString("workspace.dragSnap.zoneBlur", default: "Overlay zone blur"),
                subtitle: localizationManager.localizedString("workspace.dragSnap.zoneBlur.subtitle", default: "Blur of the zone under the pointer. 0% is fully transparent."),
                value: $settings.dragZoneBlur
            )
            Divider().padding(.horizontal, 14)
            settingToggleRow(
                title: localizationManager.localizedString("workspace.dragSnap.showTitle", default: "Show layout and zone name"),
                subtitle: localizationManager.localizedString("workspace.dragSnap.showTitle.subtitle", default: "Display the names at the top of the screen while dragging."),
                isOn: $settings.dragShowsTitle
            )
            resetButtonRow(localizationManager.localizedString("workspace.dragSnap.reset", default: "Reset Overlay to Defaults")) {
                settings.resetDragOverlayAppearance()
            }
            Divider().padding(.horizontal, 14)
            settingToggleRow(
                title: localizationManager.localizedString("designer.enableDesigner", default: "Enable layout designer tab"),
                subtitle: localizationManager.localizedString("designer.basicPreserved", default: "Basic snapping and shortcuts remain available."),
                isOn: $designerManager.designerEnabled
            )
            if designerManager.designerEnabled {
                Divider().padding(.horizontal, 14)
                settingToggleRow(
                    title: localizationManager.localizedString("workspace.customLayoutsOnly", default: "Show only custom layouts in Workspace and Quick Menu Window"),
                    subtitle: localizationManager.localizedString("workspace.customLayoutsOnly.subtitle", default: "Hide basic snap options in Workspace and the drag overlay. Needs a saved layout."),
                    isOn: $designerManager.showsOnlyCustomLayouts
                )
                .disabled(designerManager.configuration.layouts.isEmpty)
            }
            Divider().padding(.horizontal, 14)
            settingToggleRow(
                title: localizationManager.localizedString("transfer.enableLayoutTransfer", default: "Enable export and import in Workspace and Designer"),
                subtitle: localizationManager.localizedString("transfer.enableLayoutTransfer.subtitle", default: "Show export and import actions for workspaces and layout templates."),
                isOn: $settings.layoutTransferEnabled
            )
            if let error = designerManager.error {
                Text(localizationManager.localizedString(
                    "designer.storageError", default: "Designer data could not be loaded or saved: %@", error.localizedDescription
                ))
                .font(.system(size: 11))
                .foregroundColor(.red)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
        }
    }

    private var workspaceRecallSettingsSection: some View {
        settingsSection(localizationManager.localizedString("sidebar.recall", default: "Workspace Recall Behavior")) {
            settingToggleRow(
                title: localizationManager.localizedString("workspace.autoLaunchClosed", default: "Auto-launch closed apps on Recall"),
                subtitle: localizationManager.localizedString("workspace.autoLaunchClosed.subtitle", default: "If an app saved in a slot isn't running, open it before tiling."),
                isOn: $settings.autoLaunchClosedApps
            )
            Divider().padding(.horizontal, 14)
            settingToggleRow(
                title: localizationManager.localizedString("workspace.hideAfterRecall", default: "Hide Slotnr window after recalling a slot"),
                subtitle: localizationManager.localizedString("workspace.hideAfterRecall.subtitle", default: "Focus immediately on your restored workspace apps."),
                isOn: $settings.hideWindowAfterRecall
            )
        }
    }

    private func hotkeyModifiersRow(
        title: String,
        group: HotkeyManager.ShortcutGroup,
        keyPath: KeyPath<AppSettings, ShortcutModifiers>,
        excluding: ShortcutModifiers? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(localizationManager.localizedString("shortcuts.modifiers", default: "Global shortcut modifiers; may override other apps."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Picker("", selection: Binding(
                    get: { settings[keyPath: keyPath] },
                    set: { hotkeyManager.updateModifiers($0, for: group) }
                )) {
                    ForEach(ShortcutModifiers.keyboardChoices.filter { $0 != excluding }, id: \.self) { modifiers in
                        Text(modifiers.symbols).tag(modifiers)
                    }
                }
                .labelsHidden()
                .accessibilityLabel(Text(title))
                .frame(width: 145)
            }
            if hotkeyManager.failedGroups.contains(group) {
                Text(localizationManager.localizedString("shortcuts.unavailable", default: "Could not register this shortcut. It may be used by macOS or another app."))
                    .font(.system(size: 11))
                    .foregroundColor(.red)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
    
    private var shortcutsSettingsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            if !hotkeyManager.failedGroups.isEmpty {
                Text(localizationManager.localizedString("shortcuts.unavailable", default: "Could not register this shortcut. It may be used by macOS or another app."))
                    .font(.system(size: 11))
                    .foregroundColor(.red)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(localizationManager.localizedString("shortcuts.workspace.title", default: "Workspace Recall & Capture"))
                    .font(.system(size: 13.5, weight: .semibold))
                Text(localizationManager.localizedString("shortcuts.workspace.description", default: "Trigger any saved desktop slot globally from any Space."))
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
                
                groupedCard {
                    hotkeyModifiersRow(
                        title: localizationManager.localizedString("shortcuts.recallSlots", default: "Recall Workspace Slots 1 – 9"),
                        group: .recall,
                        keyPath: \.recallShortcutModifiers,
                        excluding: settings.captureShortcutModifiers
                    )
                    Divider().padding(.horizontal, 14)
                    hotkeyModifiersRow(
                        title: localizationManager.localizedString("shortcuts.captureSlots", default: "Capture Current Space to Slot 1 – 9"),
                        group: .capture,
                        keyPath: \.captureShortcutModifiers,
                        excluding: settings.recallShortcutModifiers
                    )
                }
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text(localizationManager.localizedString("shortcuts.snap.title", default: "Window Snapping"))
                    .font(.system(size: 13.5, weight: .semibold))
                Text(localizationManager.localizedString("shortcuts.snap.description", default: "Instant window tiling shortcuts for the active frontmost window."))
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
                
                groupedCard {
                    hotkeyModifiersRow(
                        title: localizationManager.localizedString("shortcuts.snap.title", default: "Window Snapping"),
                        group: .window,
                        keyPath: \.windowShortcutModifiers
                    )
                    Divider().padding(.horizontal, 14)
                    shortcutRow(title: localizationManager.localizedString("shortcuts.snapLeft", default: "Snap Left Half / Right Half"), keys: settings.windowShortcutModifiers.symbolComponents + ["← / →"])
                    Divider().padding(.horizontal, 14)
                    shortcutRow(title: localizationManager.localizedString("shortcuts.maximize", default: "Maximize Window"), keys: settings.windowShortcutModifiers.symbolComponents + ["↑ / ↩"])
                    Divider().padding(.horizontal, 14)
                    shortcutRow(title: localizationManager.localizedString("shortcuts.center", default: "Center Window"), keys: settings.windowShortcutModifiers.symbolComponents + ["C"])
                    Divider().padding(.horizontal, 14)
                    shortcutRow(title: localizationManager.localizedString("shortcuts.autoAlign", default: "Auto-align windows"), keys: HotkeyManager.autoAlignModifiers.symbolComponents + ["A"])
                    if hotkeyManager.failedGroups.contains(.autoAlign) {
                        Text(localizationManager.localizedString("shortcuts.unavailable", default: "Could not register this shortcut. It may be used by macOS or another app."))
                            .font(.system(size: 11))
                            .foregroundColor(.red)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 8)
                    }
                    Divider().padding(.horizontal, 14)
                    shortcutRow(title: localizationManager.localizedString("shortcuts.restore", default: "Restore Original Size & Position"), keys: settings.windowShortcutModifiers.symbolComponents + ["↓"])
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(localizationManager.localizedString("workspace.dragSnap", default: "Drag to snap"))
                    .font(.system(size: 13.5, weight: .semibold))
                Text(systemDragTilingEnabled
                    ? localizationManager.localizedString("workspace.dragSnap.blocked", default: "Turn off macOS drag tiling to use Drag to snap.")
                    : settings.dragSnappingEnabled
                    ? localizationManager.localizedString("workspace.dragSnap.subtitle", default: "Hold the chosen keys while dragging to show layouts.")
                    : localizationManager.localizedString("shortcuts.dragSnap.disabled", default: "Turn on Drag to snap in Snapping & Layouts to change these keys."))
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)

                groupedCard {
                    HStack {
                        Text(localizationManager.localizedString("workspace.dragSnap.activation", default: "Drag activation keys"))
                            .font(.system(size: 12.5, weight: .semibold))
                        Spacer()
                        Picker("", selection: $settings.dragActivationModifiers) {
                            ForEach(ShortcutModifiers.choices(excluding: settings.dragCycleModifier), id: \.self) { modifiers in
                                Text(modifiers.symbols).tag(modifiers)
                            }
                        }
                        .labelsHidden()
                        .accessibilityLabel(Text(localizationManager.localizedString("workspace.dragSnap.activation", default: "Drag activation keys")))
                        .frame(width: 145)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    Divider().padding(.horizontal, 14)
                    HStack {
                        Text(localizationManager.localizedString("workspace.dragSnap.cycle", default: "Change layout key"))
                            .font(.system(size: 12.5, weight: .semibold))
                        Spacer()
                        Picker("", selection: $settings.dragCycleModifier) {
                            ForEach(ShortcutModifier.allCases.filter {
                                !settings.dragActivationModifiers.contains(ShortcutModifiers(rawValue: $0.rawValue))
                            }) { modifier in
                                Text(modifier.symbol).tag(modifier)
                            }
                        }
                        .labelsHidden()
                        .accessibilityLabel(Text(localizationManager.localizedString("workspace.dragSnap.cycle", default: "Change layout key")))
                        .frame(width: 145)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                .disabled(!settings.dragSnappingEnabled || systemDragTilingEnabled)
            }

            resetButtonRow(localizationManager.localizedString("shortcuts.reset", default: "Reset Shortcuts to Defaults")) {
                settings.resetShortcuts()
                hotkeyManager.registerHotkeys()
            }
        }
    }

    private func resetButtonRow(_ title: String, action: @escaping () -> Void) -> some View {
        HStack {
            Spacer()
            Button(title, action: action)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
    
    private var appearanceSettingsSection: some View {
        settingsSection(localizationManager.localizedString("appearance.language.title", default: "Appearance & Language")) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizationManager.localizedString("preview.windowLimit", default: "Preview window limit"))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(localizationManager.localizedString("preview.windowLimit.subtitle", default: "Maximum windows shown in desktop and saved layout previews."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Picker(localizationManager.localizedString("preview.windowLimit", default: "Preview window limit"), selection: $settings.previewWindowLimit) {
                    ForEach(PreviewWindowLimit.allCases) { option in
                        Text(verbatim: "\(option.rawValue)").tag(option)
                    }
                }
                .labelsHidden()
                .frame(width: 145)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            Divider().padding(.horizontal, 14)
            settingToggleRow(
                title: localizationManager.localizedString("preview.layers", default: "Show window layers"),
                subtitle: localizationManager.localizedString("preview.layers.subtitle", default: "Separate overlapping windows in the live desktop preview."),
                isOn: $settings.previewShowsLayers
            )
            Divider().padding(.horizontal, 14)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizationManager.localizedString("appearance.language.theme", default: "Theme"))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(localizationManager.localizedString("appearance.language.theme.subtitle", default: "Choose the appearance used throughout Slotnr."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Picker("", selection: Binding(
                    get: { settings.theme },
                    set: { newValue in
                        settings.theme = newValue
                        AppDelegate.shared?.applyTheme(newValue)
                    }
                )) {
                    ForEach(AppTheme.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                .labelsHidden()
                .frame(width: 145)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            Divider().padding(.horizontal, 14)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizationManager.localizedString("appearance.language.scrollType", default: "Scroll Type"))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(localizationManager.localizedString("appearance.language.scrollType.subtitle", default: "Choose how scroll indicators appear in Slotnr's panes."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Picker("", selection: $settings.scrollType) {
                    ForEach(ScrollType.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                .labelsHidden()
                .frame(width: 145)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            Divider().padding(.horizontal, 14)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizationManager.localizedString("appearance.language.appLanguage", default: "Language"))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(localizationManager.localizedString("appearance.language.appLanguage.subtitle", default: "Choose the language used for the Slotnr interface."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Picker("", selection: Binding(
                    get: { settings.language },
                    set: { newValue in
                        localizationManager.setLanguage(newValue)
                    }
                )) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                .labelsHidden()
                .frame(width: 145)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }
    
    private var updatesSettingsSection: some View {
        settingsSection(localizationManager.localizedString("sidebar.updates", default: "Updates")) {
            settingToggleRow(
                title: localizationManager.localizedString("updates.automatic", default: "Automatic updates"),
                subtitle: localizationManager.localizedString("updates.automatic.subtitle", default: "Look for a new Slotnr version in the background and install it when available."),
                isOn: Binding(
                    get: { settings.autoUpdateEnabled },
                    set: { newValue in
                        settings.autoUpdateEnabled = newValue
                        AppDelegate.shared?.setAutoUpdateEnabled(newValue)
                    }
                )
            )
            Divider().padding(.horizontal, 14)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizationManager.localizedString("updates.check", default: "Check for updates"))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(localizationManager.localizedString("updates.check.description", default: "Look for a new version right away, even when automatic updates are off."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(localizationManager.localizedString("updates.checkNow", default: "Check Now")) {
                    AppDelegate.shared?.checkForUpdatesManually()
                }
                .disabled(!settings.autoUpdateConfigured)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }
    
    private var privacySettingsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
        settingsSection(localizationManager.localizedString("sidebar.privacy", default: "Privacy & Analytics")) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(accessibilityManager.isTrusted ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        Text(localizationManager.localizedString("privacy.accessibility", default: "Accessibility"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                    Text(localizationManager.localizedString("privacy.accessibility.subtitle", default: "Slotnr needs Accessibility access to snap, save, and recall window layouts. Enable it under System Settings → Privacy & Security → System & App Protection Override (on earlier macOS versions this is listed under Device Control and Data Access)."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button(localizationManager.localizedString(accessibilityManager.isTrusted ? "privacy.manage" : "privacy.openSettings", default: accessibilityManager.isTrusted ? "Manage…" : "Open System Settings")) {
                    if accessibilityManager.isTrusted {
                        accessibilityManager.openAccessibilitySettings()
                    } else {
                        accessibilityManager.requestPermission()
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            Divider().padding(.horizontal, 14)
            settingToggleRow(
                title: localizationManager.localizedString("privacy.analytics", default: "Share anonymous usage data"),
                subtitle: localizationManager.localizedString("privacy.analytics.subtitle", default: "Send Slotnr anonymous event data to Google Analytics to help understand how the app is used. No personal information is collected."),
                isOn: Binding(
                    get: { settings.analyticsEnabled },
                    set: { newValue in
                        settings.analyticsEnabled = newValue
                        AppDelegate.shared?.setAnalyticsEnabled(newValue)
                    }
                )
            )
        }
        settingsSection(localizationManager.localizedString("metrics.history", default: "Active time history")) {
            settingToggleRow(
                title: localizationManager.localizedString("metrics.track", default: "Track active app time"),
                subtitle: localizationManager.localizedString("metrics.track.subtitle", default: "Store foreground app time, slot placement and resource averages locally while Slotnr runs. Stops after 5 minutes without input and during sleep or screen lock. Requires the Metrics tab to be enabled."),
                isOn: $metricsManager.tracksActivity
            )
            .disabled(!metricsManager.enabled)
            Divider().padding(.horizontal, 14)
            HStack {
                Text(localizationManager.localizedString("metrics.retention", default: "Keep history for days"))
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                Stepper(value: $metricsManager.retentionDays, in: 1...365) {
                    Text("\(metricsManager.retentionDays)")
                        .font(.system(size: 12).monospacedDigit())
                }
                .fixedSize()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            Divider().padding(.horizontal, 14)
            HStack {
                Text(localizationManager.localizedString("metrics.clear", default: "Clear activity history"))
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                Button(localizationManager.localizedString("common.clear", default: "Clear")) {
                    confirmsMetricsClear = true
                }
                .disabled(metricsManager.history.isEmpty && metricsManager.historyError == nil)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        }
        .confirmationDialog(
            localizationManager.localizedString("metrics.clear.confirm", default: "Delete all activity history?"),
            isPresented: $confirmsMetricsClear,
            titleVisibility: .visible
        ) {
            Button(localizationManager.localizedString("common.clear", default: "Clear"), role: .destructive) {
                metricsManager.clearHistory()
            }
            Button(localizationManager.localizedString("common.cancel", default: "Cancel"), role: .cancel) {}
        }
    }
    
    private var aboutSettingsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            aboutDetailsSection
            supportCard
        }
    }

    private var aboutDetailsSection: some View {
        settingsSection(localizationManager.localizedString("sidebar.about", default: "About Slotnr")) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    SlotnrLogoMark(size: 38)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(localizationManager.localizedString("about.appName", default: "Slotnr"))
                            .font(.system(size: 12.5, weight: .semibold))
                        Text(localizationManager.localizedString("about.tagline", default: "Slot and Recall"))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(localizationManager.localizedString("about.version.format", default: "Version %@", appVersion))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                        Link(destination: URL(string: "https://github.com/suriyaprakhash/slotnr/releases")!) {
                            Text(localizationManager.localizedString("about.whatsNew", default: "What's new"))
                                .font(.system(size: 11, weight: .medium))
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                
                Divider().padding(.horizontal, 14)

                HStack {
                    Text(localizationManager.localizedString("about.build", default: "Build"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(appBuildNumber)
                        .font(.system(size: 11.5))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                
                Divider().padding(.horizontal, 14)
                
                HStack {
                    Text(localizationManager.localizedString("about.developer", default: "Developer"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(localizationManager.localizedString("about.developer.name", default: "Suriya Prakhash Deenadayalan"))
                        .font(.system(size: 11.5))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                
                Divider().padding(.horizontal, 14)
                
                HStack {
                    Text(localizationManager.localizedString("about.license.section", default: "License"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.secondary)
                    Spacer()
                    Link(destination: URL(string: "https://raw.githubusercontent.com/suriyaprakhash/slotnr/refs/heads/main/LICENSE")!) {
                        Text(localizationManager.localizedString("about.license.gpl", default: "GPLv3 (open source)"))
                            .font(.system(size: 11.5))
                            .foregroundColor(.accentColor)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                
                Divider().padding(.horizontal, 14)
                
                HStack(spacing: 12) {
                    Text(localizationManager.localizedString("about.feedback", default: "Share feedback"))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: openFeedbackMail) {
                        Label(localizationManager.localizedString("about.feedback.email", default: "Email us"), systemImage: "envelope")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.accentColor)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                
                Divider().padding(.horizontal, 14)
                
                HStack(spacing: 12) {
                    Text(localizationManager.localizedString("about.moreInfo", default: "More information and latest updates"))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                    Link(destination: URL(string: "https://slotnr.suriyaprakhash.com/")!) {
                        Label(localizationManager.localizedString("about.website", default: "Visit website"), systemImage: "arrow.up.right")
                            .font(.system(size: 11, weight: .medium))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
    }

    private var supportCard: some View {
        groupedCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(localizationManager.localizedString("about.support", default: "Love Slotnr? Help it keep growing"))
                    .font(.system(size: 12.5, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(SupportDestination.allCases) { destination in
                        Link(destination: destination.url) {
                            Label(
                                localizationManager.localizedString(destination.localizationKey, default: destination.defaultLabel),
                                systemImage: destination.systemImage
                            )
                            .font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.accentColor)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }
    
    private func shortcutRow(title: String, keys: [String]) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(.primary)
            Spacer()
            ShortcutKeySequence(keys)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
    
    private func openFeedbackMail() {
        let body = """
        \(localizationManager.localizedString("about.email.subject", default: "Slotnr feedback"))

        \(localizationManager.localizedString("about.email.appVersion", default: "App version: %@", appVersion))
        \(localizationManager.localizedString("about.email.macOS", default: "macOS: %@", ProcessInfo.processInfo.operatingSystemVersionString))

        \(localizationManager.localizedString("about.email.prompt", default: "Your feedback:"))

        """
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "contact@suriyaprakhash.com"
        components.queryItems = [
            URLQueryItem(name: "subject", value: localizationManager.localizedString("about.email.subject", default: "Slotnr feedback")),
            URLQueryItem(name: "body", value: body)
        ]
        if let url = components.url {
            NSWorkspace.shared.open(url)
        }
    }

    private func exportWorkspaceLayouts() {
        guard let data = try? slotManager.exportLayoutData() else { return }
        let panel = NSSavePanel()
        panel.title = localizationManager.localizedString("transfer.exportWorkspaces", default: "Export workspaces")
        panel.nameFieldStringValue = "Slotnr Workspaces.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.exportSuccess", default: "Workspace layouts exported successfully."
            )
        } catch {
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.exportFailed", default: "Could not export workspace layouts: %@", error.localizedDescription
            )
        }
    }

    private func importWorkspaceLayouts() {
        let panel = NSOpenPanel()
        panel.title = localizationManager.localizedString("transfer.importWorkspaces", default: "Import workspaces")
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard url.startAccessingSecurityScopedResource() else {
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.accessDenied", default: "Slotnr could not access the selected file."
            )
            return
        }
        defer { url.stopAccessingSecurityScopedResource() }
        do {
            let count = try slotManager.importLayoutData(Data(contentsOf: url))
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.importWorkspaceSuccess", default: "Imported %@ workspace layouts.", count
            )
        } catch {
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.importFailed", default: "Import failed: %@", error.localizedDescription
            )
        }
    }

    private func exportDesignerLayouts(ids: Set<UUID>? = nil) {
        guard let data = try? designerManager.exportLayoutData(ids: ids) else { return }
        let panel = NSSavePanel()
        panel.title = localizationManager.localizedString("transfer.exportTemplates", default: "Export layout templates")
        panel.nameFieldStringValue = "Slotnr Layout Templates.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.exportSuccess", default: "Layout templates exported successfully."
            )
        } catch {
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.exportFailed", default: "Could not export layout templates: %@", error.localizedDescription
            )
        }
    }

    private func importDesignerLayouts() {
        let panel = NSOpenPanel()
        panel.title = localizationManager.localizedString("transfer.importTemplates", default: "Import layout templates")
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard url.startAccessingSecurityScopedResource() else {
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.accessDenied", default: "Slotnr could not access the selected file."
            )
            return
        }
        defer { url.stopAccessingSecurityScopedResource() }
        do {
            let count = try designerManager.importLayoutData(Data(contentsOf: url))
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.importTemplateSuccess", default: "Imported %@ layout templates.", count
            )
        } catch {
            layoutTransferStatus = localizationManager.localizedString(
                "transfer.importFailed", default: "Import failed: %@", error.localizedDescription
            )
        }
    }
    
    private var systemTilingPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizationManager.localizedString("workspace.macosTiling", default: "macOS window tiling"))
                        .font(.system(size: 12, weight: .semibold))
                    Text(localizationManager.localizedString("workspace.macosTiling.subtitle", default: "Change edge-drag and Option-drag tiling in Desktop & Dock → Windows."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(localizationManager.localizedString("privacy.openSettings", default: "Open System Settings")) {
                    windowManager.openSystemTilingSettings()
                }
            }
            HStack(spacing: 14) {
                systemTilingStatus(.screenEdges, name: localizationManager.localizedString("workspace.macosTiling.screenEdges", default: "Screen edges"))
                systemTilingStatus(.menuBar, name: localizationManager.localizedString("workspace.macosTiling.menuBar", default: "Menu bar"))
                systemTilingStatus(.optionKey, name: localizationManager.localizedString("workspace.macosTiling.optionKey", default: "⌥ Option key"))
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }

    private func systemTilingStatus(_ option: WindowManager.SystemDragTiling, name: String) -> some View {
        let isOn = systemDragTiling.contains(option)
        return HStack(spacing: 4) {
            Image(systemName: isOn ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundColor(isOn ? .orange : .green)
                .accessibilityHidden(true)
            Text(isOn
                ? localizationManager.localizedString("workspace.macosTiling.on", default: "%@: On", name)
                : localizationManager.localizedString("workspace.macosTiling.off", default: "%@: Off", name))
        }
        .font(.system(size: 11))
    }

    private func settingToggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.checkbox)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
    
    private func groupedCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.slotnrCardBg(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.slotnrBorder(colorScheme), lineWidth: 1)
        )
    }
}
