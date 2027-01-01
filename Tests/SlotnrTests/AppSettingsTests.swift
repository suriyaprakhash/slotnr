import Testing
import Foundation
@testable import Slotnr

@Suite("AppSettings")
struct AppSettingsTests {
    @Test("release plist enables Sparkle checks with a daily interval")
    func updateCheckConfiguration() throws {
        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let plistURL = repositoryRoot.appendingPathComponent("Resources/Info.plist")
        let plist = try PropertyListSerialization.propertyList(
            from: Data(contentsOf: plistURL),
            options: [],
            format: nil
        ) as? [String: Any]

        #expect(plist?["SUEnableAutomaticChecks"] as? Bool == true)
        #expect(plist?["SUScheduledCheckInterval"] as? Int == 86400)
    }

    private func freshDefaults() -> UserDefaults {
        let name = "test.slotnr.\(UUID().uuidString.lowercased())"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    /// Each test gets its own store pair so nothing leaks through the shared
    /// standard/legacy domains (which on a developer machine hold real data).
    private func freshStores() -> (defaults: UserDefaults, legacy: UserDefaults) {
        (freshDefaults(), freshDefaults())
    }

    @Test("launch at login defaults on for new installations")
    func launchAtLoginDefaultsOn() {
        let stores = freshStores()
        var enabled = false
        var requests: [Bool] = []
        let model = MenuBarViewModel(
            defaults: stores.defaults,
            legacyDefaults: stores.legacy,
            loginItemEnabled: { enabled },
            setLoginItemEnabled: { requested in
                requests.append(requested)
                enabled = requested
            }
        )
        #expect(requests == [true])
        #expect(model.launchAtLogin)
        #expect(stores.defaults.bool(forKey: "launchAtLogin"))

        model.toggleLaunchAtLogin(false)
        #expect(!model.launchAtLogin)
        #expect(!stores.defaults.bool(forKey: "launchAtLogin"))
    }

    @Test("existing installations do not automatically enable launch at login")
    func launchAtLoginPreservesExistingInstall() {
        for key in ["slotnr_showMenuBarIcon", "slotr_showMenuBarIcon", "launchAtLogin"] {
            let stores = freshStores()
            stores.defaults.set(false, forKey: key)
            var requests: [Bool] = []
            let model = MenuBarViewModel(
                defaults: stores.defaults,
                legacyDefaults: stores.legacy,
                loginItemEnabled: { false },
                setLoginItemEnabled: { requests.append($0) }
            )
            #expect(requests.isEmpty)
            #expect(!model.launchAtLogin)
        }
        let stores = freshStores()
        stores.legacy.set(false, forKey: "slotr_showMenuBarIcon")
        var requests: [Bool] = []
        _ = MenuBarViewModel(
            defaults: stores.defaults,
            legacyDefaults: stores.legacy,
            loginItemEnabled: { false },
            setLoginItemEnabled: { requests.append($0) }
        )
        #expect(requests.isEmpty)
    }

    @Test("login item failure and external changes reflect the system state")
    func launchAtLoginReflectsSystemState() {
        enum Failure: Error { case registration }
        let stores = freshStores()
        var enabled = false
        let model = MenuBarViewModel(
            defaults: stores.defaults,
            legacyDefaults: stores.legacy,
            loginItemEnabled: { enabled },
            setLoginItemEnabled: { _ in throw Failure.registration }
        )
        #expect(!model.launchAtLogin)
        #expect(!stores.defaults.bool(forKey: "launchAtLogin"))
        enabled = true
        model.refreshLaunchAtLogin()
        #expect(model.launchAtLogin)
    }

    @Test("defaults apply when nothing is stored")
    func defaultsWhenUnset() {
        let stores = freshStores()
        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)

        #expect(settings.showMenuBarIcon == true)
        #expect(settings.autoLaunchClosedApps == true)
        #expect(settings.hideWindowAfterRecall == true)
        #expect(settings.followSelectedWindow == true)
        #expect(settings.previewWindowLimit == .eight)
        #expect(settings.previewShowsLayers == false)
        #expect(settings.windowGapPadding == .subtle)
        #expect(settings.autoUpdateEnabled == true)
        #expect(settings.scrollType == .native)
        #expect(settings.theme == .system)
        #expect(settings.analyticsEnabled == true)
        #expect(settings.layoutTransferEnabled == true)
        #expect(settings.dragSnappingEnabled == true)
        #expect(settings.dragActivationModifiers == [.option])
        #expect(settings.dragCycleModifier == .shift)
        #expect(settings.recallShortcutModifiers == [.control, .option])
        #expect(settings.captureShortcutModifiers == [.control, .option, .shift])
        #expect(settings.windowShortcutModifiers == [.control, .option])

        // Defaults are persisted on first launch.
        #expect(stores.defaults.bool(forKey: "slotnr_showMenuBarIcon") == true)
        #expect(stores.defaults.bool(forKey: "slotnr_followSelectedWindow") == true)
        #expect(stores.defaults.integer(forKey: "slotnr_windowGapPadding") == 8)
        #expect(stores.defaults.bool(forKey: "slotnr_autoUpdateEnabled") == true)
        #expect(stores.defaults.integer(forKey: "slotnr_scrollType") == 0)
        #expect(stores.defaults.integer(forKey: "slotnr_theme") == 0)
        #expect(stores.defaults.bool(forKey: "slotnr_analyticsEnabled") == true)
        #expect(stores.defaults.bool(forKey: "slotnr_layoutTransferEnabled") == true)
    }

    @Test("previous default drag shortcut migrates to Option while custom shortcuts remain")
    func dragActivationDefaultMigration() {
        let defaultStores = freshStores()
        defaultStores.defaults.set(
            ShortcutModifiers.control.union(.option).rawValue,
            forKey: "slotnr_dragActivationModifiers"
        )
        let migrated = AppSettings(defaults: defaultStores.defaults, legacyDefaults: defaultStores.legacy)
        #expect(migrated.dragActivationModifiers == [.option])
        #expect(defaultStores.defaults.integer(forKey: "slotnr_dragActivationModifiers") == ShortcutModifiers.option.rawValue)

        let customStores = freshStores()
        customStores.defaults.set(ShortcutModifiers.command.rawValue, forKey: "slotnr_dragActivationModifiers")
        let custom = AppSettings(defaults: customStores.defaults, legacyDefaults: customStores.legacy)
        #expect(custom.dragActivationModifiers == [.command])
    }

    @Test("changes are persisted to the store")
    func changesPersist() {
        let stores = freshStores()
        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)

        settings.showMenuBarIcon = false
        settings.autoLaunchClosedApps = false
        settings.hideWindowAfterRecall = false
        settings.followSelectedWindow = false
        settings.previewWindowLimit = .sixtyFour
        settings.previewShowsLayers = true
        settings.windowGapPadding = .airy
        settings.autoUpdateEnabled = false
        settings.scrollType = .rail
        settings.theme = .dark
        settings.analyticsEnabled = false
        settings.layoutTransferEnabled = false
        settings.dragSnappingEnabled = false
        settings.dragActivationModifiers = [.shift]
        settings.dragCycleModifier = .command
        settings.recallShortcutModifiers = [.command]
        settings.captureShortcutModifiers = [.command, .shift]
        settings.windowShortcutModifiers = [.option, .shift]

        #expect(stores.defaults.bool(forKey: "slotnr_showMenuBarIcon") == false)
        #expect(stores.defaults.bool(forKey: "slotnr_autoLaunchClosedApps") == false)
        #expect(stores.defaults.bool(forKey: "slotnr_hideWindowAfterRecall") == false)
        #expect(stores.defaults.bool(forKey: "slotnr_followSelectedWindow") == false)
        #expect(stores.defaults.integer(forKey: "slotnr_windowGapPadding") == 16)
        #expect(stores.defaults.bool(forKey: "slotnr_autoUpdateEnabled") == false)
        #expect(stores.defaults.integer(forKey: "slotnr_scrollType") == 1)
        #expect(stores.defaults.integer(forKey: "slotnr_theme") == 2)
        #expect(stores.defaults.bool(forKey: "slotnr_analyticsEnabled") == false)
        #expect(stores.defaults.bool(forKey: "slotnr_layoutTransferEnabled") == false)
        #expect(stores.defaults.bool(forKey: "slotnr_dragSnappingEnabled") == false)

        // A fresh instance picks the stored values up.
        let reloaded = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)
        #expect(reloaded.showMenuBarIcon == false)
        #expect(reloaded.followSelectedWindow == false)
        #expect(reloaded.previewWindowLimit == .sixtyFour)
        #expect(reloaded.previewShowsLayers == true)
        #expect(reloaded.windowGapPadding == .airy)
        #expect(reloaded.autoUpdateEnabled == false)
        #expect(reloaded.scrollType == .rail)
        #expect(reloaded.theme == .dark)
        #expect(reloaded.analyticsEnabled == false)
        #expect(reloaded.layoutTransferEnabled == false)
        #expect(reloaded.dragSnappingEnabled == false)
        #expect(reloaded.dragActivationModifiers == [.shift])
        #expect(reloaded.dragCycleModifier == .command)
        #expect(reloaded.recallShortcutModifiers == [.command])
        #expect(reloaded.captureShortcutModifiers == [.command, .shift])
        #expect(reloaded.windowShortcutModifiers == [.option, .shift])
    }

    @Test("invalid preview limits restore the default")
    func invalidPreviewLimit() {
        let stores = freshStores()
        stores.defaults.set(1000, forKey: "slotnr_previewWindowLimit")
        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)

        #expect(settings.previewWindowLimit == .eight)
        #expect(stores.defaults.integer(forKey: "slotnr_previewWindowLimit") == 8)
    }

    @Test("preview layer depths follow overlapping windows")
    func previewLayerDepths() {
        let first = CGRect(x: 0, y: 0, width: 100, height: 100)
        let separate = CGRect(x: 200, y: 0, width: 100, height: 100)
        #expect(PreviewLayerLayout.depths(for: []) == [])
        #expect(PreviewLayerLayout.depths(for: [first, separate, first, first]) == [0, 0, 1, 2])
    }

    @Test("preview limit selects windows without reversing their stacking order")
    func previewWindowLimit() {
        #expect(PreviewLayerLayout.drawIndices(windowCount: 70, limit: 8, frontToBack: true) == Array((0..<8).reversed()))
        #expect(PreviewLayerLayout.drawIndices(windowCount: 70, limit: 64, frontToBack: true) == Array((0..<64).reversed()))
        #expect(PreviewLayerLayout.drawIndices(windowCount: 9, limit: 16, frontToBack: false) == Array(0..<9))
    }

    @Test("invalid drag shortcut settings restore a usable default")
    func invalidDragShortcuts() {
        let stores = freshStores()
        stores.defaults.set(ShortcutModifiers.shift.rawValue, forKey: "slotnr_dragActivationModifiers")
        stores.defaults.set(ShortcutModifier.shift.rawValue, forKey: "slotnr_dragCycleModifier")
        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)
        #expect(settings.dragActivationModifiers == .defaultActivation)
        #expect(settings.dragCycleModifier == .shift)
        #expect(stores.defaults.integer(forKey: "slotnr_dragActivationModifiers") == ShortcutModifiers.defaultActivation.rawValue)
    }

    @Test("conflicting or invalid keyboard shortcut modifiers restore defaults")
    func invalidKeyboardShortcuts() {
        let stores = freshStores()
        stores.defaults.set(ShortcutModifiers.command.rawValue, forKey: "slotnr_recallShortcutModifiers")
        stores.defaults.set(ShortcutModifiers.command.rawValue, forKey: "slotnr_captureShortcutModifiers")
        stores.defaults.set(32, forKey: "slotnr_windowShortcutModifiers")
        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)
        #expect(settings.recallShortcutModifiers == [.control, .option])
        #expect(settings.captureShortcutModifiers == [.control, .option, .shift])
        #expect(settings.windowShortcutModifiers == [.control, .option])
    }

    @Test("reset restores shortcuts and overlay appearance and persists them")
    func resetToDefaults() {
        let stores = freshStores()
        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)
        settings.recallShortcutModifiers = [.control, .option, .shift]
        settings.captureShortcutModifiers = [.control, .option]
        settings.windowShortcutModifiers = .option
        settings.dragActivationModifiers = .shift
        settings.dragCycleModifier = .command
        settings.dragScreenBlur = 80

        settings.resetShortcuts()
        settings.resetDragOverlayAppearance()

        let reloaded = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)
        #expect(reloaded.recallShortcutModifiers == [.control, .option])
        #expect(reloaded.captureShortcutModifiers == [.control, .option, .shift])
        #expect(reloaded.windowShortcutModifiers == [.control, .option])
        #expect(reloaded.dragActivationModifiers == .defaultActivation)
        #expect(reloaded.dragCycleModifier == .shift)
        #expect(reloaded.dragScreenBlur == 70)
    }

    @Test("legacy slotr_ keys in the same domain are migrated")
    func legacyKeyMigration() {
        let stores = freshStores()
        stores.defaults.set(false, forKey: "slotr_showMenuBarIcon")
        stores.defaults.set(16, forKey: "slotr_windowGapPadding")

        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)

        #expect(settings.showMenuBarIcon == false)
        #expect(settings.windowGapPadding == .airy)
        // Migrated values land under the new keys.
        #expect(stores.defaults.bool(forKey: "slotnr_showMenuBarIcon") == false)
        #expect(stores.defaults.integer(forKey: "slotnr_windowGapPadding") == 16)
    }

    @Test("legacy keys from the old bundle domain are migrated")
    func legacyBundleDomainMigration() {
        let stores = freshStores()
        stores.legacy.set(false, forKey: "slotr_hideWindowAfterRecall")

        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)

        #expect(settings.hideWindowAfterRecall == false)
        #expect(stores.defaults.bool(forKey: "slotnr_hideWindowAfterRecall") == false)
    }

    @Test("existing new keys win over legacy values")
    func existingKeysWin() {
        let stores = freshStores()
        stores.defaults.set(false, forKey: "slotnr_showMenuBarIcon")
        stores.defaults.set(true, forKey: "slotr_showMenuBarIcon")
        stores.legacy.set(true, forKey: "slotr_showMenuBarIcon")

        let settings = AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy)

        #expect(settings.showMenuBarIcon == false)
    }

    @Test("gap padding parses stored raw values with fallback")
    func gapPaddingRawValues() {
        let stores = freshStores()

        stores.defaults.set(0, forKey: "slotnr_windowGapPadding")
        #expect(AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy).windowGapPadding == .flush)

        stores.defaults.set(8, forKey: "slotnr_windowGapPadding")
        #expect(AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy).windowGapPadding == .subtle)

        stores.defaults.set(16, forKey: "slotnr_windowGapPadding")
        #expect(AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy).windowGapPadding == .airy)

        stores.defaults.set(999, forKey: "slotnr_windowGapPadding")
        #expect(AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy).windowGapPadding == .subtle)
    }

    @Test("theme parses stored raw values with fallback")
    func themeRawValues() {
        let stores = freshStores()

        stores.defaults.set(0, forKey: "slotnr_theme")
        #expect(AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy).theme == .system)

        stores.defaults.set(1, forKey: "slotnr_theme")
        #expect(AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy).theme == .light)

        stores.defaults.set(2, forKey: "slotnr_theme")
        #expect(AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy).theme == .dark)

        stores.defaults.set(999, forKey: "slotnr_theme")
        #expect(AppSettings(defaults: stores.defaults, legacyDefaults: stores.legacy).theme == .system)
    }
}
