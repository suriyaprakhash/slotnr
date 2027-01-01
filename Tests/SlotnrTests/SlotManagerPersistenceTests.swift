import Testing
import Foundation
@testable import Slotnr

/// Owns a temp Application Support root and a private UserDefaults suite per
/// test; cleaned up on deinit so a failed test still leaves no state behind.
final class SlotManagerFixture {
    let tempDir: URL
    let defaults: UserDefaults
    let legacyDefaults: UserDefaults
    private let suiteNames: [String]

    private static func freshSuite() -> (UserDefaults, String) {
        let name = "test.slotnr.\(UUID().uuidString.lowercased())"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (defaults, name)
    }

    init() {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("slotnr-tests-\(UUID().uuidString)")
        var names: [String] = []
        let primary = Self.freshSuite()
        defaults = primary.0
        names.append(primary.1)
        let legacy = Self.freshSuite()
        legacyDefaults = legacy.0
        names.append(legacy.1)
        suiteNames = names
    }

    deinit {
        try? FileManager.default.removeItem(at: tempDir)
        for name in suiteNames {
            UserDefaults(suiteName: name)?.removePersistentDomain(forName: name)
        }
    }

    func makeManager() -> SlotManager {
        SlotManager(appSupportRoot: tempDir, defaults: defaults, legacyDefaults: legacyDefaults)
    }
}

@Suite("SlotManager persistence and slot ops")
struct SlotManagerPersistenceTests {

    private func makeWindow(index: Int = 0, appName: String = "Safari", bundleId: String = "com.apple.Safari") -> SavedWindow {
        SavedWindow(bundleId: bundleId, appName: appName, windowTitle: "w\(index)", x: Double(index), y: 0, width: 800, height: 600, windowIndex: index)
    }

    private func makeSlot(id: Int, name: String? = nil, windows: [SavedWindow]) -> LayoutSlot {
        LayoutSlot(id: id, name: name, updatedAt: Date(timeIntervalSince1970: 1_700_000_000), windows: windows)
    }

    private func writeSlotsFile(to directory: URL, slots: [LayoutSlot]) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(slots)
        try data.write(to: directory.appendingPathComponent("slots.json"), options: .atomic)
    }

    private func setSlotsDefaults(_ slots: [LayoutSlot], forKey key: String, in store: UserDefaults) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        store.set(try encoder.encode(slots), forKey: key)
    }

    @Test("previously profile-tagged workspaces remain visible and retain their windows")
    func legacyProfileSlots() throws {
        let fixture = SlotManagerFixture()
        let saved = [makeSlot(id: 1, windows: [makeWindow()]), makeSlot(id: 2, windows: [makeWindow(index: 1)])]
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(saved)
        var records = try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        records[0]["profileID"] = UUID().uuidString
        fixture.defaults.set(try JSONSerialization.data(withJSONObject: records), forKey: "slotnr_saved_slots")
        let manager = fixture.makeManager()
        #expect(manager.slots.map(\.id) == [1, 2])
        #expect(manager.slots.map(\.windows) == saved.map(\.windows))
    }

    // MARK: - Loading

    @Test("slots load from the Application Support file")
    func loadsFromFile() throws {
        let fixture = SlotManagerFixture()
        try writeSlotsFile(to: fixture.tempDir.appendingPathComponent("Slotnr", isDirectory: true), slots: [
            makeSlot(id: 1, name: "Work", windows: [makeWindow(index: 0), makeWindow(index: 1, appName: "Terminal", bundleId: "com.apple.Terminal")])
        ])

        let manager = fixture.makeManager()

        #expect(manager.slots.count == 1)
        #expect(manager.slots[0].name == "Work")
        #expect(manager.slots[0].windows.count == 2)
    }

    @Test("legacy display metadata is inferred only from matching resolutions")
    func backfillsLegacyDisplayMetadata() {
        let legacy = makeSlot(id: 1, name: "Work", windows: [makeWindow()])
        var legacyWithResolution = legacy
        legacyWithResolution.screenWidth = 1920
        legacyWithResolution.screenHeight = 1080
        let unmatched = LayoutSlot(
            id: 2,
            name: "Travel",
            windows: [makeWindow()],
            screenWidth: 1280,
            screenHeight: 800
        )
        let displays = [
            SavedDisplay(displayIndex: 0, name: "Built-in Display", width: 1920, height: 1080),
            SavedDisplay(displayIndex: 1, name: "External Display", width: 1920, height: 1080),
            SavedDisplay(displayIndex: 2, name: "Other Display", width: 2560, height: 1440)
        ]

        let upgraded = SlotManager.backfillLegacyDisplayMetadata(
            [legacyWithResolution, unmatched],
            availableDisplays: displays,
            primaryDisplayIndex: 0
        )

        #expect(upgraded[0].displays == [displays[0]])
        #expect(upgraded[0].displaySummary == "Built-in Display · 1920 × 1080")
        #expect(upgraded[1].displays == nil)
        #expect(upgraded[1].screenWidth == 1280)
    }

    @Test("recall warns only when a saved resolution is not connected")
    func detectsResolutionMismatch() {
        var slot = makeSlot(id: 1, windows: [makeWindow()])
        let laptop = CGSize(width: 1512, height: 982)
        let monitor = CGSize(width: 2560, height: 1440)

        #expect(SlotManager.missingResolutions(for: slot, connected: [laptop]).isEmpty)

        slot.screenWidth = 2560
        slot.screenHeight = 1440
        #expect(SlotManager.missingResolutions(for: slot, connected: [laptop]) == [monitor])
        #expect(SlotManager.missingResolutions(for: slot, connected: [laptop, monitor]).isEmpty)

        slot.displays = [SavedDisplay(displayIndex: 0, name: "Built-in Display", width: 1512, height: 982)]
        #expect(SlotManager.missingResolutions(for: slot, connected: [laptop]).isEmpty)
    }

    @Test("empty slots are filtered out on load")
    func emptySlotsFiltered() throws {
        let fixture = SlotManagerFixture()
        try writeSlotsFile(to: fixture.tempDir.appendingPathComponent("Slotnr", isDirectory: true), slots: [
            makeSlot(id: 1, windows: []),
            makeSlot(id: 2, name: "Keep", windows: [makeWindow()])
        ])

        let manager = fixture.makeManager()

        #expect(manager.slots.count == 1)
        #expect(manager.slots[0].id == 2)
    }

    @Test("legacy Slotr directory is moved to Slotnr and loaded")
    func legacyDirectoryMoved() throws {
        let fixture = SlotManagerFixture()
        try writeSlotsFile(to: fixture.tempDir.appendingPathComponent("Slotr", isDirectory: true), slots: [
            makeSlot(id: 1, name: "Legacy", windows: [makeWindow()])
        ])

        let manager = fixture.makeManager()

        #expect(FileManager.default.fileExists(atPath: fixture.tempDir.appendingPathComponent("Slotnr/slots.json").path))
        #expect(FileManager.default.fileExists(atPath: fixture.tempDir.appendingPathComponent("Slotr/slots.json").path) == false)
        #expect(manager.slots.count == 1)
        #expect(manager.slots[0].name == "Legacy")
    }

    @Test("slots fall back to the legacy slotr key in defaults")
    func defaultsFallbackLegacyKey() throws {
        let fixture = SlotManagerFixture()
        try setSlotsDefaults([makeSlot(id: 1, name: "LegacyKey", windows: [makeWindow()])], forKey: "slotr_saved_slots", in: fixture.defaults)

        let manager = fixture.makeManager()

        #expect(manager.slots.count == 1)
        #expect(manager.slots[0].name == "LegacyKey")
    }

    @Test("slots fall back to the ancient macsnap key in defaults")
    func defaultsFallbackMacsnapKey() throws {
        let fixture = SlotManagerFixture()
        try setSlotsDefaults([makeSlot(id: 1, name: "Macsnap", windows: [makeWindow()])], forKey: "macsnap_saved_slots", in: fixture.defaults)

        let manager = fixture.makeManager()

        #expect(manager.slots.count == 1)
        #expect(manager.slots[0].name == "Macsnap")
    }

    @Test("the current slotnr key wins over legacy keys")
    func currentKeyWins() throws {
        let fixture = SlotManagerFixture()
        try setSlotsDefaults([makeSlot(id: 1, name: "Current", windows: [makeWindow()])], forKey: "slotnr_saved_slots", in: fixture.defaults)
        try setSlotsDefaults([makeSlot(id: 2, name: "Legacy", windows: [makeWindow()])], forKey: "slotr_saved_slots", in: fixture.defaults)

        let manager = fixture.makeManager()

        #expect(manager.slots.count == 1)
        #expect(manager.slots[0].name == "Current")
    }

    @Test("workspace export and import validate and merge layouts")
    func workspaceTransfer() throws {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        manager.slots = [
            makeSlot(id: 1, name: "A", windows: [makeWindow()])
        ]

        let exported = try manager.exportLayoutData()
        let envelopeDecoder = JSONDecoder()
        envelopeDecoder.dateDecodingStrategy = .iso8601
        let envelope = try envelopeDecoder.decode(SlotLayoutExport.self, from: exported)
        #expect(envelope.format == "slotnr-layout-export")
        #expect(envelope.type == "workspaces")
        #expect(envelope.layouts.count == 1)

        let imported = try manager.importLayoutData(exported)
        #expect(imported == 1)
        #expect(manager.slots.count == 2)
        #expect(manager.slots.last?.name == "A")
        #expect(manager.slots.last?.id == 2)

        #expect(throws: LayoutTransferError.invalidJSON) {
            try manager.importLayoutData(Data("not json".utf8))
        }
        #expect(throws: LayoutTransferError.unsupportedFormat) {
            try manager.importLayoutData(Data("{\"hello\":\"world\"}".utf8))
        }
    }

    // MARK: - Saving

    @Test("saveSlots writes both defaults and the file")
    func saveSlotsWritesBoth() throws {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        var savedSlot = makeSlot(id: 1, name: "Saved", windows: [makeWindow()])
        savedSlot.displays = [
            SavedDisplay(displayIndex: 0, name: "Studio Display", width: 1920, height: 1080)
        ]
        manager.slots = [savedSlot]
        manager.saveSlots()

        // Dates are persisted as ISO-8601 strings (matching loadSlots).
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // Defaults
        let defaultsData = fixture.defaults.data(forKey: "slotnr_saved_slots")
        #expect(defaultsData != nil)
        #expect(try decoder.decode([LayoutSlot].self, from: defaultsData!).count == 1)

        // File
        let filePath = fixture.tempDir.appendingPathComponent("Slotnr/slots.json")
        #expect(FileManager.default.fileExists(atPath: filePath.path))
        let fileSlots = try decoder.decode([LayoutSlot].self, from: Data(contentsOf: filePath))
        #expect(fileSlots.count == 1)
        #expect(fileSlots[0].name == "Saved")
        #expect(fileSlots[0].windows.count == 1)
        #expect(fileSlots[0].displays == savedSlot.displays)
        #expect(try decoder.decode([LayoutSlot].self, from: defaultsData!)[0].displays == savedSlot.displays)
    }

    @Test("slots round trip across manager instances")
    func roundTripAcrossInstances() {
        let fixture = SlotManagerFixture()
        let first = fixture.makeManager()
        first.slots = [
            makeSlot(id: 1, name: "A", windows: [makeWindow(index: 0), makeWindow(index: 1, appName: "Terminal", bundleId: "com.apple.Terminal")]),
            makeSlot(id: 2, name: "B", windows: [makeWindow(index: 2, appName: "Xcode", bundleId: "com.apple.dt.Xcode")])
        ]
        first.saveSlots()

        let second = fixture.makeManager()

        #expect(second.slots.count == 2)
        #expect(second.slots.map(\.name) == ["A", "B"])
        #expect(second.slots[0].windows.count == 2)
        #expect(second.slots[1].windows.count == 1)
    }

    @Test("clearing all slots persists an empty workspace and cancels editing")
    func clearAllSlots() throws {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        manager.slots = [
            makeSlot(id: 1, windows: [makeWindow()]),
            makeSlot(id: 2, windows: [makeWindow(index: 1)])
        ]
        manager.saveSlots()
        manager.startEditing(slot: manager.slots[0])

        manager.clearAllSlots()

        #expect(manager.slots.isEmpty)
        #expect(manager.editingSlotId == nil)
        #expect(manager.editingName.isEmpty)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let defaultsData = try #require(fixture.defaults.data(forKey: "slotnr_saved_slots"))
        #expect(try decoder.decode([LayoutSlot].self, from: defaultsData).isEmpty)
        let fileData = try Data(contentsOf: fixture.tempDir.appendingPathComponent("Slotnr/slots.json"))
        #expect(try decoder.decode([LayoutSlot].self, from: fileData).isEmpty)
        #expect(fixture.makeManager().slots.isEmpty)
    }

    // MARK: - Slot ops

    @Test("nextSlotID picks the first free id and respects the cap")
    func nextSlotID() {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        #expect(manager.nextSlotID() == 1)

        manager.slots = [makeSlot(id: 1, windows: [makeWindow()]), makeSlot(id: 3, windows: [makeWindow()])]
        #expect(manager.nextSlotID() == 2)

        manager.slots = (1...SlotManager.maxSlotCount).map { makeSlot(id: $0, windows: [makeWindow()]) }
        #expect(manager.nextSlotID() == nil)
    }

    @Test("moveSlot reorders slots and rejects invalid moves")
    func moveSlot() {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        manager.slots = (1...4).map { makeSlot(id: $0, windows: [makeWindow()]) }

        // The slot lands immediately before the destination slot.
        #expect(manager.moveSlot(id: 1, before: 4) == true)
        #expect(manager.slots.map(\.id) == [1, 2, 3, 4])
        #expect(manager.slots.map(\.name) == ["Slot 1", "Slot 2", "Slot 3", "Slot 4"])

        #expect(manager.moveSlot(id: 4, before: 1) == true)
        #expect(manager.slots.map(\.id) == [1, 2, 3, 4])

        #expect(manager.moveSlot(id: 99, before: 1) == false, "unknown source id")
        #expect(manager.moveSlot(id: 1, before: 99) == false, "unknown destination id")
        #expect(manager.moveSlot(id: 1, before: 1) == false, "moving before itself")
        #expect(manager.slots.map(\.id) == [1, 2, 3, 4], "failed moves must not reorder")
    }

    @Test("moveSlot changes shortcut IDs while preserving custom names")
    func moveSlotUpdatesShortcutIDsAndPreservesCustomNames() {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        manager.slots = [
            makeSlot(id: 1, name: "Work", windows: [makeWindow()]),
            makeSlot(id: 2, name: "Focus", windows: [makeWindow(index: 1)])
        ]
        let workReorderID = manager.slots[0].reorderID
        let focusReorderID = manager.slots[1].reorderID

        #expect(manager.moveSlot(id: 2, before: 1) == true)
        #expect(manager.slots.map(\.id) == [1, 2])
        #expect(manager.slots[0].name == "Focus")
        #expect(manager.slots[1].name == "Work")
        #expect(manager.slots[0].reorderID == focusReorderID)
        #expect(manager.slots[1].reorderID == workReorderID)
        #expect(manager.slot(for: 1)?.name == "Focus")
        #expect(manager.slot(for: 2)?.name == "Work")
    }

    @Test("renameSlot updates the name with whitespace trimming and fallback")
    func renameSlot() {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        manager.slots = [makeSlot(id: 1, name: "Old", windows: [makeWindow()])]

        manager.renameSlot(slotId: 1, newName: "  Dev ")
        #expect(manager.slots[0].name == "Dev")

        manager.renameSlot(slotId: 1, newName: "   ")
        #expect(manager.slots[0].name == "Slot 1")

        manager.renameSlot(slotId: 99, newName: "Nope")
        #expect(manager.slots[0].name == "Slot 1", "renaming an unknown slot must be a no-op")
    }

    @Test("editing lifecycle: start, commit, cancel")
    func editingLifecycle() {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        manager.slots = [makeSlot(id: 1, name: "Before", windows: [makeWindow()])]

        manager.startEditing(slot: manager.slots[0])
        #expect(manager.editingSlotId == 1)
        #expect(manager.editingName == "Before")

        manager.editingName = "After"
        manager.commitEditing()
        #expect(manager.slots[0].name == "After")
        #expect(manager.editingSlotId == nil)

        manager.startEditing(slot: manager.slots[0])
        manager.cancelEditing()
        #expect(manager.editingSlotId == nil)
        #expect(manager.editingName == "")
        #expect(manager.slots[0].name == "After", "cancel must not rename")
    }

    @Test("slot(for:) returns the matching slot or nil")
    func slotLookup() {
        let fixture = SlotManagerFixture()
        let manager = fixture.makeManager()
        manager.slots = [makeSlot(id: 1, name: "A", windows: [makeWindow()]), makeSlot(id: 2, name: "B", windows: [makeWindow()])]

        #expect(manager.slot(for: 1)?.name == "A")
        #expect(manager.slot(for: 2)?.name == "B")
        #expect(manager.slot(for: 3) == nil)
    }
}
