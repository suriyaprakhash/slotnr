import Foundation

public enum WindowGapPadding: Int, CaseIterable, Identifiable {
    case flush = 0
    case subtle = 8
    case airy = 16
    
    public var id: Int { rawValue }
    
    public var label: String {
        switch self {
        case .flush: return "0 px (Flush)"
        case .subtle: return "8 px (Subtle)"
        case .airy: return "16 px (Airy)"
        }
    }
}

/// Which scroll indicator style the dashboard scrollable areas use.
public enum ScrollType: Int, CaseIterable, Identifiable {
    case native = 0
    case rail = 1

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .native: return "Native"
        case .rail: return "Dashed Rail"
        }
    }
}

/// The appearance preference for the app.
public enum AppTheme: Int, CaseIterable, Identifiable {
    case system = 0
    case light = 1
    case dark = 2

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public class AppSettings: ObservableObject {
    public static let shared = AppSettings()

    private let defaults: UserDefaults

    /// True when the app bundle carries a Sparkle feed and public key, so
    /// update checks can actually run. Local development builds without a
    /// configured key report false and hide the manual update controls.
    public var autoUpdateConfigured: Bool {
        let hasFeed = Bundle.main.infoDictionary?["SUFeedURL"] is String
        let hasKey = Bundle.main.infoDictionary?["SUPublicEDKey"] as? String
        return hasFeed && !(hasKey?.isEmpty ?? true)
    }
    
    private enum Keys {
        static let showMenuBarIcon = "slotnr_showMenuBarIcon"
        static let autoLaunchClosedApps = "slotnr_autoLaunchClosedApps"
        static let hideWindowAfterRecall = "slotnr_hideWindowAfterRecall"
        static let followSelectedWindow = "slotnr_followSelectedWindow"
        static let windowGapPadding = "slotnr_windowGapPadding"
        static let autoUpdateEnabled = "slotnr_autoUpdateEnabled"
        static let scrollType = "slotnr_scrollType"
        static let theme = "slotnr_theme"
        static let analyticsEnabled = "slotnr_analyticsEnabled"
    }
    
    @Published public var showMenuBarIcon: Bool {
        didSet {
            defaults.set(showMenuBarIcon, forKey: Keys.showMenuBarIcon)
        }
    }
    
    @Published public var autoLaunchClosedApps: Bool {
        didSet {
            defaults.set(autoLaunchClosedApps, forKey: Keys.autoLaunchClosedApps)
        }
    }
    
    @Published public var hideWindowAfterRecall: Bool {
        didSet {
            defaults.set(hideWindowAfterRecall, forKey: Keys.hideWindowAfterRecall)
        }
    }

    @Published public var followSelectedWindow: Bool {
        didSet {
            defaults.set(followSelectedWindow, forKey: Keys.followSelectedWindow)
        }
    }
    
    @Published public var windowGapPadding: WindowGapPadding {
        didSet {
            defaults.set(windowGapPadding.rawValue, forKey: Keys.windowGapPadding)
        }
    }

    @Published public var autoUpdateEnabled: Bool {
        didSet {
            defaults.set(autoUpdateEnabled, forKey: Keys.autoUpdateEnabled)
        }
    }

    @Published public var scrollType: ScrollType {
        didSet {
            defaults.set(scrollType.rawValue, forKey: Keys.scrollType)
        }
    }

    @Published public var theme: AppTheme {
        didSet {
            defaults.set(theme.rawValue, forKey: Keys.theme)
        }
    }

    /// Whether Slotnr may send anonymous usage data to Google Analytics.
    /// Stored as a plain flag; the AppDelegate reads it on launch and toggles
    /// the Firebase Analytics collection accordingly.
    @Published public var analyticsEnabled: Bool {
        didSet {
            defaults.set(analyticsEnabled, forKey: Keys.analyticsEnabled)
        }
    }
    
    /// Internal injectable initializer (used by tests); the app keeps using
    /// `AppSettings.shared`, which defaults to `UserDefaults.standard`.
    init(defaults: UserDefaults = .standard, legacyDefaults: UserDefaults? = nil) {
        self.defaults = defaults
        Self.migrateLegacyKeys(into: defaults, from: legacyDefaults)
        if defaults.object(forKey: Keys.showMenuBarIcon) == nil {
            defaults.set(true, forKey: Keys.showMenuBarIcon)
        }
        if defaults.object(forKey: Keys.autoLaunchClosedApps) == nil {
            defaults.set(true, forKey: Keys.autoLaunchClosedApps)
        }
        if defaults.object(forKey: Keys.hideWindowAfterRecall) == nil {
            defaults.set(true, forKey: Keys.hideWindowAfterRecall)
        }
        if defaults.object(forKey: Keys.followSelectedWindow) == nil {
            defaults.set(true, forKey: Keys.followSelectedWindow)
        }
        if defaults.object(forKey: Keys.windowGapPadding) == nil {
            defaults.set(WindowGapPadding.subtle.rawValue, forKey: Keys.windowGapPadding)
        }
        if defaults.object(forKey: Keys.autoUpdateEnabled) == nil {
            defaults.set(true, forKey: Keys.autoUpdateEnabled)
        }
        if defaults.object(forKey: Keys.scrollType) == nil {
            defaults.set(ScrollType.native.rawValue, forKey: Keys.scrollType)
        }
        if defaults.object(forKey: Keys.theme) == nil {
            defaults.set(AppTheme.system.rawValue, forKey: Keys.theme)
        }
        if defaults.object(forKey: Keys.analyticsEnabled) == nil {
            defaults.set(true, forKey: Keys.analyticsEnabled)
        }
        
        self.showMenuBarIcon = defaults.bool(forKey: Keys.showMenuBarIcon)
        self.autoLaunchClosedApps = defaults.bool(forKey: Keys.autoLaunchClosedApps)
        self.hideWindowAfterRecall = defaults.bool(forKey: Keys.hideWindowAfterRecall)
        self.followSelectedWindow = defaults.bool(forKey: Keys.followSelectedWindow)
        let rawGap = defaults.integer(forKey: Keys.windowGapPadding)
        self.windowGapPadding = WindowGapPadding(rawValue: rawGap) ?? .subtle
        self.autoUpdateEnabled = defaults.bool(forKey: Keys.autoUpdateEnabled)
        let rawScroll = defaults.integer(forKey: Keys.scrollType)
        self.scrollType = ScrollType(rawValue: rawScroll) ?? .native
        let rawTheme = defaults.integer(forKey: Keys.theme)
        self.theme = AppTheme(rawValue: rawTheme) ?? .system
        self.analyticsEnabled = defaults.bool(forKey: Keys.analyticsEnabled)
    }
    
    /// One-time migration from the pre-rebrand "slotr_*" keys, including values
    /// stored under the old bundle identifier's defaults domain.
    private static func migrateLegacyKeys(into defaults: UserDefaults, from legacyDefaults: UserDefaults?) {
        let legacyDomain = legacyDefaults ?? UserDefaults(suiteName: "com.antigravity.slotr")
        let legacyKeys: [(String, String)] = [
            (Keys.showMenuBarIcon, "slotr_showMenuBarIcon"),
            (Keys.autoLaunchClosedApps, "slotr_autoLaunchClosedApps"),
            (Keys.hideWindowAfterRecall, "slotr_hideWindowAfterRecall"),
            (Keys.windowGapPadding, "slotr_windowGapPadding")
        ]
        for (newKey, oldKey) in legacyKeys {
            guard defaults.object(forKey: newKey) == nil else { continue }
            if let value = defaults.object(forKey: oldKey) {
                defaults.set(value, forKey: newKey)
            } else if let value = legacyDomain?.object(forKey: oldKey) {
                defaults.set(value, forKey: newKey)
            }
        }
    }
}
