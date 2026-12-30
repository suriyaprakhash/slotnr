import Foundation

final class DesignerStore {
    private let fileURL: URL
    private var loaded = false
    private var loadedData: Data?
    private var loadedLegacyVersion: Int?

    enum StoreError: Error, Equatable {
        case notLoaded
        case changedExternally
        case backupConflict
    }

    private struct Version: Decodable {
        let version: Int
    }

    private struct LegacyConfiguration: Decodable {
        struct Display: Decodable {
            let id: String
            let width: Double
            let height: Double
        }
        struct Profile: Decodable {
            let id: UUID
            let displays: [Display]
        }
        struct Layout: Decodable {
            let id: UUID
            let name: String
            let profileID: UUID
            let displayID: String
            let zones: [DesignerZone]
        }
        let profiles: [Profile]
        let layouts: [Layout]

        func migrate() throws -> DesignerConfiguration {
            guard Set(profiles.map(\.id)).count == profiles.count,
                  profiles.allSatisfy({ Set($0.displays.map(\.id)).count == $0.displays.count }) else {
                throw DesignerConfiguration.ValidationError.invalidContents
            }
            let migrated = try layouts.map { layout -> DesignerLayout in
                guard let display = profiles.first(where: { $0.id == layout.profileID })?
                    .displays.first(where: { $0.id == layout.displayID }),
                      display.width.isFinite, display.height.isFinite,
                      (1...65535).contains(display.width), (1...65535).contains(display.height) else {
                    throw DesignerConfiguration.ValidationError.invalidContents
                }
                return DesignerLayout(
                    id: layout.id, name: layout.name,
                    resolution: DesignerResolution(width: Int(display.width.rounded()), height: Int(display.height.rounded())),
                    zones: layout.zones
                )
            }
            return DesignerConfiguration(layouts: migrated)
        }
    }

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    func load() throws -> DesignerConfiguration {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            loaded = true
            loadedData = nil
            loadedLegacyVersion = nil
            return DesignerConfiguration()
        }
        let data = try Data(contentsOf: fileURL)
        let version = try JSONDecoder().decode(Version.self, from: data).version
        var configuration: DesignerConfiguration
        if version == 1 {
            configuration = try JSONDecoder().decode(LegacyConfiguration.self, from: data).migrate()
        } else if version == 2 {
            var migrated = try JSONDecoder().decode(DesignerConfiguration.self, from: data)
            migrated.version = DesignerConfiguration.currentVersion
            configuration = migrated
        } else if version == DesignerConfiguration.currentVersion {
            configuration = try JSONDecoder().decode(DesignerConfiguration.self, from: data)
        } else {
            throw DesignerConfiguration.ValidationError.unsupportedVersion(version)
        }
        if version < DesignerConfiguration.currentVersion {
            for layoutIndex in configuration.layouts.indices {
                for zoneIndex in configuration.layouts[layoutIndex].zones.indices {
                    if configuration.layouts[layoutIndex].zones[zoneIndex].color == nil {
                        configuration.layouts[layoutIndex].zones[zoneIndex].color = DesignerZoneColor.defaultColor(at: zoneIndex)
                    }
                }
            }
        }
        try configuration.validate()
        loadedData = data
        loaded = true
        loadedLegacyVersion = version < DesignerConfiguration.currentVersion ? version : nil
        return configuration
    }

    func save(_ configuration: DesignerConfiguration) throws {
        guard loaded else { throw StoreError.notLoaded }
        try configuration.validate()
        let current = FileManager.default.fileExists(atPath: fileURL.path)
            ? try Data(contentsOf: fileURL) : nil
        guard current == loadedData else { throw StoreError.changedExternally }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(configuration)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if let version = loadedLegacyVersion, let loadedData {
            let backup = fileURL.deletingLastPathComponent().appendingPathComponent("designer.v\(version)-backup.json")
            if FileManager.default.fileExists(atPath: backup.path) {
                guard try Data(contentsOf: backup) == loadedData else { throw StoreError.backupConflict }
            } else {
                try loadedData.write(to: backup, options: .withoutOverwriting)
            }
        }
        try data.write(to: fileURL, options: .atomic)
        loadedData = data
        loadedLegacyVersion = nil
    }
}
