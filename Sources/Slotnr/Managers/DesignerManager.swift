import Foundation
import Combine

final class DesignerManager: ObservableObject {
    static let shared = DesignerManager()

    @Published private(set) var configuration: DesignerConfiguration
    @Published private(set) var drafts: [UUID: DesignerLayout] = [:]
    @Published private(set) var error: Error?
    @Published var designerEnabled: Bool {
        didSet { defaults.set(designerEnabled, forKey: "slotnr_designerEnabled") }
    }
    @Published var showsOnlyCustomLayouts: Bool {
        didSet { defaults.set(showsOnlyCustomLayouts, forKey: "slotnr_showsOnlyCustomLayouts") }
    }

    private let store: DesignerStore
    private let defaults: UserDefaults
    private var canWrite = true

    init(
        store: DesignerStore = DesignerStore(fileURL: FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first!.appendingPathComponent("Slotnr/designer.json")),
        defaults: UserDefaults = .standard
    ) {
        self.store = store
        self.defaults = defaults
        self.designerEnabled = defaults.bool(forKey: "slotnr_designerEnabled")
        self.showsOnlyCustomLayouts = defaults.bool(forKey: "slotnr_showsOnlyCustomLayouts")
        do {
            self.configuration = try store.load()
        } catch {
            self.configuration = DesignerConfiguration()
            self.error = error
            self.canWrite = false
        }
    }

    var isWritable: Bool { canWrite }

    var usesCustomLayoutsOnly: Bool {
        designerEnabled && showsOnlyCustomLayouts && !configuration.layouts.isEmpty
    }

    func layoutForEditing(_ id: UUID) -> DesignerLayout? {
        drafts[id] ?? configuration.layouts.first { $0.id == id }
    }

    func editDraft(_ id: UUID, _ change: (inout DesignerLayout) -> Void) {
        guard canWrite, let saved = configuration.layouts.first(where: { $0.id == id }) else { return }
        var draft = drafts[id] ?? saved
        change(&draft)
        if draft == saved {
            drafts.removeValue(forKey: id)
        } else {
            drafts[id] = draft
        }
    }

    @discardableResult
    func saveDraft(_ id: UUID) -> Bool {
        guard var draft = drafts[id], configuration.layouts.contains(where: { $0.id == id }) else { return false }
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard update({ configuration in
            guard let index = configuration.layouts.firstIndex(where: { $0.id == id }) else { return }
            configuration.layouts[index] = draft
        }) else { return false }
        drafts.removeValue(forKey: id)
        return true
    }

    func discardDraft(_ id: UUID) {
        drafts.removeValue(forKey: id)
    }

    /// Moves a layout into the target's position, so either end of the list is reachable.
    @discardableResult
    func moveLayout(_ id: UUID, to targetID: UUID) -> Bool {
        guard id != targetID,
              let source = configuration.layouts.firstIndex(where: { $0.id == id }),
              let target = configuration.layouts.firstIndex(where: { $0.id == targetID }) else { return false }
        return update { $0.layouts.insert($0.layouts.remove(at: source), at: target) }
    }

    @discardableResult
    func update(_ change: (inout DesignerConfiguration) -> Void) -> Bool {
        guard canWrite else { return false }
        var next = configuration
        change(&next)
        do {
            try store.save(next)
            configuration = next
            error = nil
            return true
        } catch {
            self.error = error
            return false
        }
    }

    @discardableResult
    func clearAllLayouts() -> Bool {
        guard update({ $0.layouts.removeAll() }) else { return false }
        drafts.removeAll()
        return true
    }

    func exportLayoutData(ids: Set<UUID>? = nil) throws -> Data {
        let layouts = configuration.layouts.filter { layout in
            ids == nil || ids?.contains(layout.id) == true
        }
        guard !layouts.isEmpty else { throw LayoutTransferError.invalidContents }
        let envelope = DesignerLayoutExport(layouts: layouts)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(envelope)
    }

    @discardableResult
    func importLayoutData(_ data: Data) throws -> Int {
        let decoder = JSONDecoder()
        guard let envelope = try? decoder.decode(DesignerLayoutExport.self, from: data) else {
            if (try? JSONSerialization.jsonObject(with: data)) != nil {
                throw LayoutTransferError.unsupportedFormat
            }
            throw LayoutTransferError.invalidJSON
        }
        guard envelope.format == DesignerLayoutExport.format else {
            throw LayoutTransferError.unsupportedFormat
        }
        guard envelope.type == DesignerLayoutExport.type else {
            throw LayoutTransferError.unsupportedFormat
        }
        guard envelope.version == DesignerLayoutExport.currentVersion else {
            throw LayoutTransferError.unsupportedVersion(envelope.version)
        }
        guard !envelope.layouts.isEmpty,
              Set(envelope.layouts.map(\.id)).count == envelope.layouts.count else {
            throw LayoutTransferError.invalidContents
        }

        var existingIDs = Set(configuration.layouts.map(\.id))
        var next = configuration
        for layout in envelope.layouts {
            var copy = layout
            if existingIDs.contains(copy.id) {
                copy.id = UUID()
            }
            existingIDs.insert(copy.id)
            next.layouts.append(copy)
        }
        do {
            try next.validate()
        } catch {
            throw LayoutTransferError.invalidContents
        }
        guard update({ $0 = next }) else {
            throw LayoutTransferError.invalidContents
        }
        return envelope.layouts.count
    }
}
