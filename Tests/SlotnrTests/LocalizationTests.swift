import Foundation
import Testing
@testable import Slotnr

@Suite("Localization")
struct LocalizationTests {
    @Test("language picker puts system first and sorts languages alphabetically")
    func languagePickerOrdering() {
        #expect(AppLanguage.allCases.map(\.id) == [
            AppLanguage.system.id,
            AppLanguage.arabic.id,
            AppLanguage.chinese.id,
            AppLanguage.english.id,
            AppLanguage.french.id,
            AppLanguage.german.id,
            AppLanguage.hindi.id,
            AppLanguage.japanese.id,
            AppLanguage.kannada.id,
            AppLanguage.malayalam.id,
            AppLanguage.portuguese.id,
            AppLanguage.russian.id,
            AppLanguage.spanish.id,
            AppLanguage.tamil.id,
            AppLanguage.telugu.id
        ])
    }

    @Test("all localization tables are complete and consistent")
    func localizationTablesAreConsistent() throws {
        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let resourcesURL = repositoryRoot.appendingPathComponent("Resources", isDirectory: true)
        let languageDirectories = try FileManager.default.contentsOfDirectory(
            at: resourcesURL,
            includingPropertiesForKeys: [.isDirectoryKey]
        ).filter { $0.pathExtension == "lproj" }

        var tables: [String: [String: String]] = [:]
        for directory in languageDirectories {
            let stringsURL = directory.appendingPathComponent("Localizable.strings")
            let data = try Data(contentsOf: stringsURL)
            let propertyList = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            guard let table = propertyList as? [String: String] else {
                throw NSError(domain: "LocalizationTests", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "Expected a string dictionary in \(stringsURL.path)"
                ])
            }
            let code = directory.deletingPathExtension().lastPathComponent
            tables[code] = table

            let duplicates = duplicateKeys(in: data)
            #expect(duplicates.isEmpty, "\(code) has duplicate keys: \(duplicates)")
        }

        guard let englishTable = tables["en"] else {
            Issue.record("Resources/en.lproj/Localizable.strings is required")
            return
        }

        let englishKeys = Set(englishTable.keys)
        for language in AppLanguage.allCases {
            #expect(tables[language.code] != nil, "Missing table for AppLanguage code \(language.code)")
        }

        for (code, table) in tables where code != "en" {
            let keys = Set(table.keys)
            #expect(keys == englishKeys, "\(code) key set differs from English (missing: \(englishKeys.subtracting(keys)), extra: \(keys.subtracting(englishKeys)))")

            for key in englishKeys.intersection(keys) {
                #expect(
                    placeholders(in: table[key] ?? "") == placeholders(in: englishTable[key] ?? ""),
                    "\(code) placeholder mismatch for \(key)"
                )
            }
        }

        let sourceKeys = try literalLocalizationKeys(in: repositoryRoot.appendingPathComponent("Sources/Slotnr", isDirectory: true))
        let missingKeys = sourceKeys.filter { englishTable[$0] == nil }.sorted()
        #expect(missingKeys.isEmpty, "Localization keys missing from English: \(missingKeys)")
    }

    @Test("user-visible text is not hardcoded")
    func userVisibleTextIsNotHardcoded() throws {
        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Slotnr", isDirectory: true)
        // Common places where a string literal is shown to the user.
        let expression = try NSRegularExpression(pattern:
            #"(?:\b(?:Text|Button|Label|Toggle|Picker|TextField|Section|Menu|help|accessibilityLabel|accessibilityHint|navigationTitle)\(\s*|\b(?:message|messageText|informativeText|toolTip|placeholderString|title|withTitle)\s*[:=]\s*)""#
        )
        let brandNames = ["Slotnr"]
        let enumerator = FileManager.default.enumerator(at: sourceRoot, includingPropertiesForKeys: nil)
        var offenders: [String] = []

        while let fileURL = enumerator?.nextObject() as? URL {
            guard fileURL.pathExtension == "swift" else { continue }
            let source = try String(contentsOf: fileURL, encoding: .utf8)
            let range = NSRange(source.startIndex..., in: source)
            for match in expression.matches(in: source, range: range) {
                guard let matchRange = Range(match.range, in: source) else { continue }
                var text = literalText(in: source, from: matchRange.upperBound)
                for name in brandNames {
                    text = text.replacingOccurrences(of: name, with: "")
                }
                if text.range(of: #"\p{L}{2}"#, options: .regularExpression) != nil {
                    let line = source[..<matchRange.lowerBound].filter(\.isNewline).count + 1
                    offenders.append("\(fileURL.lastPathComponent):\(line) \"\(text)\"")
                }
            }
        }
        #expect(offenders.isEmpty, "Use LocalizationManager.localizedString for: \(offenders)")
    }

    /// The fixed text of a string literal starting after its opening quote, without interpolations.
    private func literalText(in source: String, from start: String.Index) -> String {
        var text = ""
        var interpolationDepth = 0
        var index = start
        while index < source.endIndex {
            let character = source[index]
            index = source.index(after: index)
            if interpolationDepth > 0 {
                if character == "(" { interpolationDepth += 1 }
                if character == ")" { interpolationDepth -= 1 }
            } else if character == "\\", index < source.endIndex {
                if source[index] == "(" { interpolationDepth = 1 }
                index = source.index(after: index)
            } else if character == "\"" {
                break
            } else {
                text.append(character)
            }
        }
        return text
    }

    private func literalLocalizationKeys(in sourceRoot: URL) throws -> Set<String> {
        let pattern = #"(?:localizedString|localized)\s*\(\s*"([^"]*)""#
        let expression = try NSRegularExpression(pattern: pattern)
        let enumerator = FileManager.default.enumerator(
            at: sourceRoot,
            includingPropertiesForKeys: [.isRegularFileKey]
        )
        var keys: Set<String> = []

        while let fileURL = enumerator?.nextObject() as? URL {
            guard fileURL.pathExtension == "swift" else {
                continue
            }
            let source = try String(contentsOf: fileURL, encoding: .utf8)
            let range = NSRange(source.startIndex..., in: source)
            for match in expression.matches(in: source, range: range) {
                guard let keyRange = Range(match.range(at: 1), in: source) else { continue }
                let key = String(source[keyRange])
                if !key.contains("\\(") {
                    keys.insert(key)
                }
            }
        }
        return keys
    }

    private func placeholders(in value: String) -> [Int: Int] {
        let characters = Array(value)
        var result: [Int: Int] = [:]
        var index = 0
        var nextSequentialPosition = 1

        while index < characters.count {
            guard characters[index] == "%" else {
                index += 1
                continue
            }
            if index + 1 < characters.count, characters[index + 1] == "%" {
                index += 2
                continue
            }

            var end = index + 1
            while end < characters.count, characters[end].isNumber {
                end += 1
            }
            if end > index + 1, end < characters.count, characters[end] == "$" {
                end += 1
            } else {
                end = index + 1
            }

            if end < characters.count, characters[end] == "@" {
                let position: Int
                if end > index + 1 {
                    position = Int(String(characters[(index + 1)..<(end - 1)])) ?? nextSequentialPosition
                } else {
                    position = nextSequentialPosition
                    nextSequentialPosition += 1
                }
                result[position, default: 0] += 1
                index = end + 1
            } else {
                index += 1
            }
        }
        return result
    }

    private func duplicateKeys(in data: Data) -> [String] {
        let characters = Array(String(decoding: data, as: UTF8.self))
        var keys: [String] = []
        var counts: [String: Int] = [:]
        var index = 0

        while index < characters.count {
            if characters[index] == "/", index + 1 < characters.count {
                if characters[index + 1] == "/" {
                    index += 2
                    while index < characters.count, characters[index] != "\n" { index += 1 }
                    continue
                }
                if characters[index + 1] == "*" {
                    index += 2
                    while index + 1 < characters.count,
                          !(characters[index] == "*" && characters[index + 1] == "/") {
                        index += 1
                    }
                    index = min(index + 2, characters.count)
                    continue
                }
            }

            guard characters[index] == "\"" else {
                index += 1
                continue
            }

            index += 1
            var key = ""
            var isEscaped = false
            while index < characters.count {
                let character = characters[index]
                index += 1
                if isEscaped {
                    key.append(character)
                    isEscaped = false
                } else if character == "\\" {
                    key.append(character)
                    isEscaped = true
                } else if character == "\"" {
                    break
                } else {
                    key.append(character)
                }
            }

            var following = index
            while following < characters.count, characters[following].isWhitespace { following += 1 }
            if following < characters.count, characters[following] == "=" {
                counts[key, default: 0] += 1
                if counts[key] == 2 {
                    keys.append(key)
                }
            }
        }
        return keys
    }
}
