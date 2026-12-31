import Testing
import Foundation
@testable import Slotnr

/// Unit tests for the dashboard's navigation structure: the top pane offers
/// only Workspace and Settings tabs, and the Settings tab exposes the main
/// settings headers (including Shortcuts) through the left sidebar.
@Suite("Dashboard navigation structure")
struct DashboardNavigationTests {
    private let vm = DashboardViewModel.shared

    @Test("dashboard window starts within the visible screen on small and large displays")
    func dashboardWindowFitsDisplay() {
        let screens = [
            CGRect(x: 0, y: 0, width: 800, height: 600),
            CGRect(x: -2560, y: 80, width: 2560, height: 1440)
        ]
        for screen in screens {
            let frame = DashboardWindowSizing.initialFrame(in: screen)
            #expect(screen.contains(frame))
            #expect(frame.width > 0 && frame.height > 0)
            #expect(frame.midX == screen.midX && frame.midY == screen.midY)
        }
        let compact = DashboardWindowSizing.initialFrame(in: screens[0])
        #expect(compact.width < 880 && compact.height < 720)
        let large = DashboardWindowSizing.initialFrame(in: screens[1])
        #expect(large.width == 880 && large.height == 720)
    }

    @Test("the top pane supports Workspace, Designer, and Settings tabs")
    func onlyWorkspaceAndSettingsTabs() {
        #expect(DashboardTab.allCases.map(\.rawValue) == ["Workspace", "Designer", "Settings"])
    }

    @Test("the workspace tab is the default selection")
    func workspaceIsDefault() {
        #expect(DashboardTab(rawValue: "Workspace") == .workspaces)
        #expect(vm.selectedTab == .workspaces)
    }

    @Test("the settings sidebar exposes the main settings headers")
    func settingsSectionsCoverTheMainHeaders() {
        let rawValues = SettingsSection.allCases.map(\.rawValue)
        #expect(rawValues == [
            "General & Startup",
            "Snapping & Layouts",
            "Workspace Recall Behavior",
            "Shortcuts",
            "Appearance & Language",
            "Updates",
            "Privacy & Analytics",
            "About Slotnr"
        ])
    }

    @Test("settings search requires every query term and ignores case and accents")
    func settingsSearchMatchesTerms() {
        let item = SettingsSearchItem(
            id: "menu-bar",
            section: .general,
            titleKey: "general.showInMenuBar",
            defaultTitle: "Show Slotnr icon in Menu Bar",
            defaultSubtitle: "Quickly recall workspaces",
            keywords: ["status item"]
        )

        #expect(item.matches("MENU quickly"))
        #expect(item.matches("státus icon"))
        #expect(!item.matches("menu missing"))
        #expect(!item.matches("   "))
    }

    @Test("editable shortcut settings are grouped and searchable under Shortcuts")
    func shortcutSettingsAreConsolidated() {
        let shortcutItems = SettingsSearchCatalog.items.filter {
            ["recall-shortcut", "capture-shortcut", "window-snapping-shortcut", "drag-activation-keys", "layout-cycle-key"].contains($0.id)
        }
        #expect(shortcutItems.count == 5)
        #expect(shortcutItems.allSatisfy { $0.section == .shortcuts })
        #expect(SettingsSearchCatalog.matchingGroups(for: "shortcut").map(\.section) == [.shortcuts])
    }

    @Test("every settings section has an icon, identity, and matching tab")
    func everySettingsSectionIsIdentifiable() {
        for section in SettingsSection.allCases {
            #expect(!section.iconName.isEmpty)
            #expect(!section.id.isEmpty)
            #expect(SettingsSection(rawValue: section.rawValue) == section)
        }
    }

    @Test("support destinations provide one complete option for each support service")
    func supportDestinationsAreComplete() {
        #expect(SupportDestination.allCases.count == 3)

        for destination in SupportDestination.allCases {
            #expect(destination.url.scheme == "https")
            #expect(destination.url.host?.isEmpty == false)
            #expect(!destination.localizationKey.isEmpty)
            #expect(!destination.defaultLabel.isEmpty)
            #expect(!destination.systemImage.isEmpty)
        }
    }
}