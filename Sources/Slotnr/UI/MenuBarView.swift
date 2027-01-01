import SwiftUI
import ServiceManagement

public enum MenuBarTab: String, CaseIterable, Identifiable {
    case slots = "Workspaces"
    case snap = "Snap Grid"
    case shortcuts = "Shortcuts"
    
    public var id: String { rawValue }
}

public class MenuBarViewModel: ObservableObject {
    public static let shared = MenuBarViewModel()

    private let defaults: UserDefaults
    private let loginItemEnabled: () -> Bool
    private let setLoginItemEnabled: (Bool) throws -> Void
    private static let launchAtLoginKey = "launchAtLogin"

    @Published public var selectedTab: MenuBarTab = .slots
    @Published public private(set) var launchAtLogin: Bool

    init(
        defaults: UserDefaults = .standard,
        legacyDefaults: UserDefaults? = nil,
        loginItemEnabled: @escaping () -> Bool = { SMAppService.mainApp.status == .enabled },
        setLoginItemEnabled: @escaping (Bool) throws -> Void = { enabled in
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        }
    ) {
        self.defaults = defaults
        self.loginItemEnabled = loginItemEnabled
        self.setLoginItemEnabled = setLoginItemEnabled
        self.launchAtLogin = loginItemEnabled()

        if defaults.object(forKey: Self.launchAtLoginKey) == nil
            && !AppSettings.hasExistingPreferences(defaults: defaults, legacyDefaults: legacyDefaults)
            && !launchAtLogin {
            toggleLaunchAtLogin(true)
        } else {
            defaults.set(launchAtLogin, forKey: Self.launchAtLoginKey)
        }
    }

    public func toggleLaunchAtLogin(_ enabled: Bool) {
        do {
            try setLoginItemEnabled(enabled)
        } catch {
            NSLog("Slotnr: Failed to update launch at login: \(error)")
        }
        refreshLaunchAtLogin()
        if launchAtLogin != enabled {
            NSLog("Slotnr: Launch at login is not in the requested state; check macOS Login Items settings")
        }
    }

    func refreshLaunchAtLogin() {
        launchAtLogin = loginItemEnabled()
        defaults.set(launchAtLogin, forKey: Self.launchAtLoginKey)
    }
}

public struct MenuBarView: View {
    var isPreview: Bool = false
    var onClosePreview: (() -> Void)? = nil
    
    @ObservedObject var accessibilityManager = AccessibilityManager.shared
    @ObservedObject var windowManager = WindowManager.shared
    @ObservedObject var slotManager = SlotManager.shared
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject private var designerManager = DesignerManager.shared
    @ObservedObject private var localizationManager = LocalizationManager.shared
    @Environment(\.colorScheme) private var colorScheme
    
    public init(isPreview: Bool = false, onClosePreview: (() -> Void)? = nil) {
        self.isPreview = isPreview
        self.onClosePreview = onClosePreview
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 8) {
                SlotnrLogoMark(size: 16)

                Circle()
                    .fill(accessibilityManager.isTrusted ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)
                
                Text(localizationManager.localizedString("menu.quickAccess", default: "Slotnr Quick Menu"))
                    .font(.system(size: 13, weight: .semibold))
                
                Spacer()
                
                if !isPreview {
                    Button(action: {
                        AppDelegate.shared?.closePopover(nil)
                        AppDelegate.shared?.showMainWindow()
                    }) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right.square")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(localizationManager.localizedString("menu.openDashboard", default: "Open Full Dashboard"))
                }
                
                if let onClosePreview {
                    Button(action: onClosePreview) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            
            Divider()
            
            // Snap & Tile Focused Window Section
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    Text(localizationManager.localizedString("menu.snapAndTile", default: "Snap & Tile Focused Window"))
                        .font(.system(size: 12.5, weight: .semibold))
                    
                    if let target = windowManager.targetWindowDetails {
                        Text(target.appName)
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
                    
                    Text(windowManager.targetWindowDetails.map {
                        $0.isOnCurrentSpace
                            ? localizationManager.localizedString("menu.hoverToPreview", default: "Hover to preview · Click to snap")
                            : localizationManager.localizedString("menu.switchToTarget", default: "Switch to target desktop to snap")
                    } ?? localizationManager.localizedString("menu.noTarget", default: "No target window"))
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                }
                
                if !designerManager.usesCustomLayoutsOnly {
                    basicSnapGrid
                }

                if designerManager.designerEnabled {
                    Divider()
                    HStack {
                        Text(localizationManager.localizedString("designer.savedLayouts", default: "Saved layouts"))
                            .font(.system(size: 11, weight: .semibold))
                        Spacer()
                        if designerManager.usesCustomLayoutsOnly {
                            restoreWindowButton
                                .frame(width: 44)
                                .disabled(!accessibilityManager.isTrusted || !windowManager.canSnapTargetWindow)
                                .opacity(windowManager.canSnapTargetWindow ? 1 : 0.45)
                        }
                    }
                    if designerManager.configuration.layouts.isEmpty {
                        Text(localizationManager.localizedString("designer.noSavedLayouts", default: "No saved layouts yet. Create one in Designer."))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    } else {
                        ScrollView {
                            DesignerSnapLayoutsView(
                                layouts: designerManager.configuration.layouts,
                                target: windowManager.targetWindowDetails,
                                snapEnabled: accessibilityManager.isTrusted && windowManager.canSnapTargetWindow
                            )
                        }
                        .frame(maxHeight: 200)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            
            Divider()
            
            // Footer Actions
            HStack {
                Button(action: captureCurrentSpaceAction) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                        Text(localizationManager.localizedString("menu.captureSpace", default: "Capture Current Space"))
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundColor(.slotnrBlue)
                }
                .buttonStyle(.plain)
                .disabled(!accessibilityManager.isTrusted)
                
                Spacer()
                
                if !accessibilityManager.isTrusted {
                    Button {
                        accessibilityManager.requestPermission()
                    } label: {
                        Text(localizationManager.localizedString("menu.grantAccess", default: "Grant Access"))
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.orange)
                    .buttonStyle(.plain)
                } else if !isPreview {
                    Button {
                        NSApplication.shared.terminate(nil)
                    } label: {
                        Text(settings.keepSnappingAfterQuit
                            ? localizationManager.localizedString("appMenu.quitCompletely", default: "Quit Completely")
                            : localizationManager.localizedString("menu.quit", default: "Quit"))
                    }
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .frame(width: 332)
        .background(Color.slotnrCardBg(colorScheme))
        .onAppear {
            accessibilityManager.checkPermission()
            windowManager.refreshTargetWindow()
        }
        .preferredColorScheme(
            settings.theme == .system ? nil :
                (settings.theme == .dark ? .dark : .light)
        )
    }

    private var basicSnapGrid: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8),
            spacing: 6
        ) {
            ForEach(SnapZone.allCases) { zone in
                Button {
                    windowManager.snapActiveWindow(to: zone)
                    DashboardViewModel.shared.stageSnapZone = zone
                } label: {
                    SnapZoneDiagram(
                        zone: zone,
                        width: 23,
                        height: 15,
                        isActive: windowManager.targetWindowDetails?.lastZone == zone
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
                                windowManager.targetWindowDetails?.lastZone == zone
                                    ? Color.slotnrBlue.opacity(0.75)
                                    : Color.slotnrBorder(colorScheme),
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .disabled(!windowManager.canSnapTargetWindow)
                .help(zone.title)
                .onHover { hovering in
                    DashboardViewModel.shared.hoveredSnapZone = hovering ? zone : nil
                }
            }

            restoreWindowButton
                .disabled(!windowManager.canSnapTargetWindow)
        }
        .disabled(!accessibilityManager.isTrusted)
        .opacity(windowManager.canSnapTargetWindow ? 1 : 0.45)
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
        .help(localizationManager.localizedString("menu.restoreWindowHelp", default: "Restore original window size and position (%@)", "\(settings.windowShortcutModifiers.compactSymbols)↓"))
    }
    
    private func captureCurrentSpaceAction() {
        guard let newSlotID = slotManager.nextSlotID() else {
            if !isPreview {
                AppDelegate.shared?.closePopover(nil)
            }
            AppDelegate.shared?.showMainWindow()
            HUDOverlay.shared.show(message: localizationManager.localizedString("hud.cannotCreateWorkspace", default: "Unable to create another workspace"), icon: "exclamationmark.triangle")
            return
        }
        slotManager.saveCurrentLayout(to: newSlotID)
    }
}
