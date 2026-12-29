import Foundation
import SwiftUI

/// Provides translated strings for the app interface.
///
/// The language preference lives on `AppSettings`, and lookups read it live,
/// so changing the language in Settings updates every visible string on the
/// next render — no restart required. Parsed tables are cached per language.
public class LocalizationManager: ObservableObject {
    public static let shared = LocalizationManager()

    private let settings = AppSettings.shared

    /// Cache of parsed translation tables keyed by language code.
    private var tableCache: [String: [String: String]] = [:]
    private let tableCacheLock = NSLock()

    /// Bumped on every language change so views can key their identity on it
    /// and rebuild immediately. Mirrors the appearance-change counter: SwiftUI
    /// can otherwise keep a subtree rendered in the old language until the
    /// window becomes key again.
    @Published public private(set) var languageChangeCount: Int = 0

    private init() {}

    /// The locale used for language-sensitive formatting.
    public var currentLocale: Locale {
        Locale(identifier: settings.language.code)
    }

    /// The language whose table is used for lookups.
    public var currentLanguage: AppLanguage {
        settings.language
    }

    /// Sets the app language, persists it, and notifies observers so the UI
    /// re-renders immediately in the new language.
    public func setLanguage(_ language: AppLanguage) {
        guard language != settings.language else { return }
        settings.language = language
        languageChangeCount += 1
        objectWillChange.send()
    }

    /// Gets a localized string for the given key, falling back to the key
    /// itself when no translation exists.
    public func localizedString(_ key: String) -> String {
        table(for: settings.language)[key] ?? key
    }

    /// Gets a localized string with an English fallback for missing keys.
    public func localizedString(_ key: String, default fallback: String) -> String {
        table(for: settings.language)[key] ?? fallback
    }

    /// Gets a localized string with an English fallback and safe format
    /// arguments. Every argument is rendered through `String(describing:)`
    /// first, so a raw `Int`/`Double` can never reach a `%@` placeholder
    /// (which would be read as an object pointer and crash).
    public func localizedString(_ key: String, default fallback: String, _ args: Any...) -> String {
        let format = table(for: settings.language)[key] ?? fallback
        var stringArgs: [CVarArg] = []
        stringArgs.reserveCapacity(args.count)
        for arg in args {
            stringArgs.append(nsstring(from: arg))
        }
        return String(format: format, arguments: stringArgs)
    }

    /// Bridges any value to an NSString so it can be used with `%@`.
    private func nsstring(from value: Any) -> String {
        if let string = value as? String {
            return string
        }
        return String(describing: value)
    }

    /// Parses a .strings file into a dictionary. Files are cached per language
    /// code because .strings contents never change at runtime.
    private func table(for language: AppLanguage) -> [String: String] {
        let code = language.code
        tableCacheLock.lock()
        let cached = tableCache[code]
        tableCacheLock.unlock()
        if let cached {
            return cached
        }

        let loadedTable = loadTable(languageCode: code)
        tableCacheLock.lock()
        defer { tableCacheLock.unlock() }
        if let cached = tableCache[code] {
            return cached
        }
        tableCache[code] = loadedTable
        return loadedTable
    }

    private func loadTable(languageCode: String) -> [String: String] {
        // Locate the .lproj directory inside the app bundle's Resources.
        guard let lprojPath = Bundle.main.path(forResource: languageCode, ofType: "lproj") else {
            return [:]
        }
        let fileURL = URL(fileURLWithPath: lprojPath).appendingPathComponent("Localizable.strings")
        guard let data = try? Data(contentsOf: fileURL),
              let parsed = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String] else {
            return [:]
        }
        return parsed
    }
}
