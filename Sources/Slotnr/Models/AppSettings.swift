import Foundation

public enum ShortcutModifier: Int, CaseIterable, Identifiable {
    case control = 1
    case option = 2
    case shift = 4
    case command = 8

    public var id: Int { rawValue }

    public var symbol: String {
        switch self {
        case .control: return "⌃"
        case .option: return "⌥"
        case .shift: return "⇧"
        case .command: return "⌘"
        }
    }

    public var keyCodes: [Int64] {
        switch self {
        case .control: return [59, 62]
        case .option: return [58, 61]
        case .shift: return [56, 60]
        case .command: return [54, 55]
        }
    }
}

public struct ShortcutModifiers: OptionSet, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let control = ShortcutModifiers(rawValue: ShortcutModifier.control.rawValue)
    public static let option = ShortcutModifiers(rawValue: ShortcutModifier.option.rawValue)
    public static let shift = ShortcutModifiers(rawValue: ShortcutModifier.shift.rawValue)
    public static let command = ShortcutModifiers(rawValue: ShortcutModifier.command.rawValue)
    public static let all: ShortcutModifiers = [.control, .option, .shift, .command]
    public static let defaultActivation: ShortcutModifiers = [.option]

    public var symbols: String {
        symbolComponents.joined(separator: " ")
    }

    public var compactSymbols: String {
        symbolComponents.joined()
    }

    public var symbolComponents: [String] {
        ShortcutModifier.allCases.filter { contains(ShortcutModifiers(rawValue: $0.rawValue)) }
            .map(\.symbol)
    }

    public static var keyboardChoices: [ShortcutModifiers] {
        (1...all.rawValue).map(ShortcutModifiers.init(rawValue:))
    }

    public var isValid: Bool {
        !isEmpty && subtracting(.all).isEmpty
    }

    public static func choices(excluding modifier: ShortcutModifier) -> [ShortcutModifiers] {
        (1...all.rawValue).map(ShortcutModifiers.init(rawValue:)).filter {
            $0.intersection(ShortcutModifiers(rawValue: modifier.rawValue)).isEmpty
        }
    }
}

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

public enum PreviewWindowLimit: Int, CaseIterable, Identifiable {
    case eight = 8, sixteen = 16, thirtyTwo = 32, sixtyFour = 64

    public var id: Int { rawValue }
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
        static let previewWindowLimit = "slotnr_previewWindowLimit"
        static let previewShowsLayers = "slotnr_previewShowsLayers"
        static let windowGapPadding = "slotnr_windowGapPadding"
        static let autoUpdateEnabled = "slotnr_autoUpdateEnabled"
        static let scrollType = "slotnr_scrollType"
        static let theme = "slotnr_theme"
        static let analyticsEnabled = "slotnr_analyticsEnabled"
        static let language = "slotnr_language"
        static let layoutTransferEnabled = "slotnr_layoutTransferEnabled"
        static let dragSnappingEnabled = "slotnr_dragSnappingEnabled"
        static let dragActivationModifiers = "slotnr_dragActivationModifiers"
        static let dragActivationDefaultMigrated = "slotnr_dragActivationDefaultMigrated"
        static let dragCycleModifier = "slotnr_dragCycleModifier"
        static let dragScreenBlur = "slotnr_dragScreenBlur"
        static let dragZoneBlur = "slotnr_dragZoneBlur"
        static let dragShowsTitle = "slotnr_dragShowsTitle"
        static let keepSnappingAfterQuit = "slotnr_keepSnappingAfterQuit"
        static let recallShortcutModifiers = "slotnr_recallShortcutModifiers"
        static let captureShortcutModifiers = "slotnr_captureShortcutModifiers"
        static let windowShortcutModifiers = "slotnr_windowShortcutModifiers"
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

    @Published public var previewWindowLimit: PreviewWindowLimit {
        didSet { defaults.set(previewWindowLimit.rawValue, forKey: Keys.previewWindowLimit) }
    }

    @Published public var previewShowsLayers: Bool {
        didSet { defaults.set(previewShowsLayers, forKey: Keys.previewShowsLayers) }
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

    @Published public var dragSnappingEnabled: Bool {
        didSet {
            defaults.set(dragSnappingEnabled, forKey: Keys.dragSnappingEnabled)
        }
    }

    @Published public var dragActivationModifiers: ShortcutModifiers {
        didSet { defaults.set(dragActivationModifiers.rawValue, forKey: Keys.dragActivationModifiers) }
    }

    @Published public var dragCycleModifier: ShortcutModifier {
        didSet { defaults.set(dragCycleModifier.rawValue, forKey: Keys.dragCycleModifier) }
    }

    /// Blur strength, in percent, of the screen behind the drag overlay.
    @Published public var dragScreenBlur: Int {
        didSet { defaults.set(dragScreenBlur, forKey: Keys.dragScreenBlur) }
    }

    /// Blur strength, in percent, of the zone under the pointer.
    @Published public var dragZoneBlur: Int {
        didSet { defaults.set(dragZoneBlur, forKey: Keys.dragZoneBlur) }
    }

    @Published public var dragShowsTitle: Bool {
        didSet { defaults.set(dragShowsTitle, forKey: Keys.dragShowsTitle) }
    }

    @Published public var keepSnappingAfterQuit: Bool {
        didSet { defaults.set(keepSnappingAfterQuit, forKey: Keys.keepSnappingAfterQuit) }
    }

    @Published public var recallShortcutModifiers: ShortcutModifiers {
        didSet { defaults.set(recallShortcutModifiers.rawValue, forKey: Keys.recallShortcutModifiers) }
    }

    @Published public var captureShortcutModifiers: ShortcutModifiers {
        didSet { defaults.set(captureShortcutModifiers.rawValue, forKey: Keys.captureShortcutModifiers) }
    }

    @Published public var windowShortcutModifiers: ShortcutModifiers {
        didSet { defaults.set(windowShortcutModifiers.rawValue, forKey: Keys.windowShortcutModifiers) }
    }

    private enum Defaults {
        static let recallShortcut: ShortcutModifiers = [.control, .option]
        static let captureShortcut: ShortcutModifiers = [.control, .option, .shift]
        static let windowShortcut: ShortcutModifiers = [.control, .option]
        static let dragCycle = ShortcutModifier.shift
        static let dragScreenBlur = 70
        static let dragZoneBlur = 100
        static let dragShowsTitle = true
    }

    /// Restores every shortcut modifier. The caller must re-register the global hotkeys.
    func resetShortcuts() {
        recallShortcutModifiers = Defaults.recallShortcut
        captureShortcutModifiers = Defaults.captureShortcut
        windowShortcutModifiers = Defaults.windowShortcut
        dragActivationModifiers = .defaultActivation
        dragCycleModifier = Defaults.dragCycle
    }

    func resetDragOverlayAppearance() {
        dragScreenBlur = Defaults.dragScreenBlur
        dragZoneBlur = Defaults.dragZoneBlur
        dragShowsTitle = Defaults.dragShowsTitle
    }

    static func hasExistingPreferences(defaults: UserDefaults, legacyDefaults: UserDefaults? = nil) -> Bool {
        let legacy = legacyDefaults ?? UserDefaults(suiteName: "com.antigravity.slotr")
        return defaults.object(forKey: Keys.showMenuBarIcon) != nil
            || defaults.object(forKey: "slotr_showMenuBarIcon") != nil
            || legacy?.object(forKey: "slotr_showMenuBarIcon") != nil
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
        if defaults.object(forKey: Keys.dragSnappingEnabled) == nil {
            defaults.set(true, forKey: Keys.dragSnappingEnabled)
        }
        
        self.showMenuBarIcon = defaults.bool(forKey: Keys.showMenuBarIcon)
        self.autoLaunchClosedApps = defaults.bool(forKey: Keys.autoLaunchClosedApps)
        self.hideWindowAfterRecall = defaults.bool(forKey: Keys.hideWindowAfterRecall)
        self.followSelectedWindow = defaults.bool(forKey: Keys.followSelectedWindow)
        if defaults.object(forKey: Keys.previewWindowLimit) == nil {
            defaults.set(PreviewWindowLimit.eight.rawValue, forKey: Keys.previewWindowLimit)
        }
        let previewLimit = defaults.integer(forKey: Keys.previewWindowLimit)
        if let limit = PreviewWindowLimit(rawValue: previewLimit) {
            self.previewWindowLimit = limit
        } else {
            NSLog("Slotnr: Invalid preview window limit; restoring default")
            self.previewWindowLimit = .eight
            defaults.set(PreviewWindowLimit.eight.rawValue, forKey: Keys.previewWindowLimit)
        }
        self.previewShowsLayers = defaults.bool(forKey: Keys.previewShowsLayers)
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
        self.dragSnappingEnabled = defaults.bool(forKey: Keys.dragSnappingEnabled)
        let storedActivationRaw = defaults.object(forKey: Keys.dragActivationModifiers)
            .map { _ in defaults.integer(forKey: Keys.dragActivationModifiers) }
        let previousDefault: ShortcutModifiers = [.control, .option]
        let activationRaw: Int
        if !defaults.bool(forKey: Keys.dragActivationDefaultMigrated) {
            activationRaw = storedActivationRaw == previousDefault.rawValue
                ? ShortcutModifiers.defaultActivation.rawValue
                : storedActivationRaw ?? ShortcutModifiers.defaultActivation.rawValue
            defaults.set(true, forKey: Keys.dragActivationDefaultMigrated)
        } else {
            activationRaw = storedActivationRaw ?? ShortcutModifiers.defaultActivation.rawValue
        }
        let cycleRaw = defaults.object(forKey: Keys.dragCycleModifier) == nil
            ? Defaults.dragCycle.rawValue : defaults.integer(forKey: Keys.dragCycleModifier)
        let activation = ShortcutModifiers(rawValue: activationRaw)
        if let cycle = ShortcutModifier(rawValue: cycleRaw),
           !activation.isEmpty,
           activation.subtracting(.all).isEmpty,
           !activation.contains(ShortcutModifiers(rawValue: cycle.rawValue)) {
            self.dragActivationModifiers = activation
            self.dragCycleModifier = cycle
        } else {
            NSLog("Slotnr: Invalid drag shortcut settings; restoring defaults")
            self.dragActivationModifiers = .defaultActivation
            self.dragCycleModifier = Defaults.dragCycle
        }
        func storedPercent(_ key: String, default fallback: Int) -> Int {
            min(100, max(0, defaults.object(forKey: key) as? Int ?? fallback))
        }
        self.dragScreenBlur = storedPercent(Keys.dragScreenBlur, default: Defaults.dragScreenBlur)
        self.dragZoneBlur = storedPercent(Keys.dragZoneBlur, default: Defaults.dragZoneBlur)
        self.dragShowsTitle = defaults.object(forKey: Keys.dragShowsTitle) as? Bool ?? Defaults.dragShowsTitle
        self.keepSnappingAfterQuit = defaults.object(forKey: Keys.keepSnappingAfterQuit) as? Bool ?? true
        func storedModifiers(_ key: String, default fallback: ShortcutModifiers) -> ShortcutModifiers {
            guard defaults.object(forKey: key) != nil else { return fallback }
            let value = ShortcutModifiers(rawValue: defaults.integer(forKey: key))
            guard value.isValid else {
                NSLog("Slotnr: Invalid shortcut modifiers for \(key); restoring default")
                return fallback
            }
            return value
        }
        let recall = storedModifiers(Keys.recallShortcutModifiers, default: Defaults.recallShortcut)
        let capture = storedModifiers(Keys.captureShortcutModifiers, default: Defaults.captureShortcut)
        if recall == capture {
            NSLog("Slotnr: Conflicting workspace shortcuts; restoring defaults")
            self.recallShortcutModifiers = Defaults.recallShortcut
            self.captureShortcutModifiers = Defaults.captureShortcut
        } else {
            self.recallShortcutModifiers = recall
            self.captureShortcutModifiers = capture
        }
        self.windowShortcutModifiers = storedModifiers(Keys.windowShortcutModifiers, default: Defaults.windowShortcut)
        defaults.set(self.dragActivationModifiers.rawValue, forKey: Keys.dragActivationModifiers)
        defaults.set(self.dragCycleModifier.rawValue, forKey: Keys.dragCycleModifier)
        defaults.set(self.recallShortcutModifiers.rawValue, forKey: Keys.recallShortcutModifiers)
        defaults.set(self.captureShortcutModifiers.rawValue, forKey: Keys.captureShortcutModifiers)
        defaults.set(self.windowShortcutModifiers.rawValue, forKey: Keys.windowShortcutModifiers)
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
