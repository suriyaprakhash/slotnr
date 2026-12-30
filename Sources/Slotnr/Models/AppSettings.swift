import Foundation

public enum WindowGapPadding: Int, CaseIterable, Identifiable {
    case flush = 0
    case subtle = 8
    case airy = 16
    
    public var id: Int { rawValue }
    
    public var label: String {
        switch self {
        case .flush: return LocalizationManager.shared.localizedString("workspace.gap.flush", default: "0 px (Flush)")
        case .subtle: return LocalizationManager.shared.localizedString("workspace.gap.subtle", default: "8 px (Subtle)")
        case .airy: return LocalizationManager.shared.localizedString("workspace.gap.airy", default: "16 px (Airy)")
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
        case .native: return LocalizationManager.shared.localizedString("appearance.scrollType.native", default: "Native")
        case .rail: return LocalizationManager.shared.localizedString("appearance.scrollType.dashedRail", default: "Dashed Rail")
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
        case .system: return LocalizationManager.shared.localizedString("appearance.theme.system", default: "System")
        case .light: return LocalizationManager.shared.localizedString("appearance.theme.light", default: "Light")
        case .dark: return LocalizationManager.shared.localizedString("appearance.theme.dark", default: "Dark")
        }
    }
}

/// The language preference for the app's interface.
public enum AppLanguage: Int, CaseIterable, Identifiable {
    case system = 0
    case arabic = 7
    case chinese = 5
    case english = 1
    case french = 3
    case german = 4
    case hindi = 10
    case japanese = 6
    case kannada = 13
    case malayalam = 14
    case portuguese = 8
    case russian = 9
    case spanish = 2
    case tamil = 11
    case telugu = 12

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .system: return LocalizationManager.shared.localizedString("appearance.language.system", default: "System Default")
        case .english: return "English"
        case .spanish: return "Español"
        case .french: return "Français"
        case .german: return "Deutsch"
        case .chinese: return "中文"
        case .japanese: return "日本語"
        case .arabic: return "العربية"
        case .portuguese: return "Português"
        case .russian: return "Русский"
        case .hindi: return "हिन्दी"
        case .tamil: return "தமிழ்"
        case .telugu: return "తెలుగు"
        case .kannada: return "ಕನ್ನಡ"
        case .malayalam: return "മലയാളം"
        }
    }

    /// The IETF language code used for localization file lookup.
    public var code: String {
        switch self {
        case .system: return "en"  // Default to English
        case .english: return "en"
        case .spanish: return "es"
        case .french: return "fr"
        case .german: return "de"
        case .chinese: return "zh"
        case .japanese: return "ja"
        case .arabic: return "ar"
        case .portuguese: return "pt"
        case .russian: return "ru"
        case .hindi: return "hi"
        case .tamil: return "ta"
        case .telugu: return "te"
        case .kannada: return "kn"
        case .malayalam: return "ml"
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
        static let language = "slotnr_language"
        static let layoutTransferEnabled = "slotnr_layoutTransferEnabled"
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
    
    /// The language preference for the app's interface.
    @Published public var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Keys.language)
        }
    }

    @Published public var layoutTransferEnabled: Bool {
        didSet {
            defaults.set(layoutTransferEnabled, forKey: Keys.layoutTransferEnabled)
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
        if defaults.object(forKey: Keys.language) == nil {
            defaults.set(AppLanguage.system.rawValue, forKey: Keys.language)
        }
        if defaults.object(forKey: Keys.layoutTransferEnabled) == nil {
            defaults.set(true, forKey: Keys.layoutTransferEnabled)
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
        let rawLanguage = defaults.integer(forKey: Keys.language)
        self.language = AppLanguage(rawValue: rawLanguage) ?? .system
        self.layoutTransferEnabled = defaults.bool(forKey: Keys.layoutTransferEnabled)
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
