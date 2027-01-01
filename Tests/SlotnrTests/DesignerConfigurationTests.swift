import Cocoa
import Testing
@testable import Slotnr

@Suite("Designer configuration")
struct DesignerConfigurationTests {
    @Test("only a window that follows the drag counts as being moved")
    func dragMovesWindow() {
        let frame = CGRect(x: -1200, y: 200, width: 800, height: 600)
        #expect(WindowManager.isWindowMove(from: frame, to: frame.offsetBy(dx: 12, dy: 0)))
        #expect(!WindowManager.isWindowMove(from: frame, to: frame))
        // Edge and Option (centered) resizes, then a tiled window restoring its size as it moves.
        #expect(!WindowManager.isWindowMove(from: frame, to: CGRect(x: -1180, y: 200, width: 780, height: 600)))
        #expect(!WindowManager.isWindowMove(from: frame, to: frame.insetBy(dx: 20, dy: 20)))
        #expect(WindowManager.isWindowMove(from: frame, to: CGRect(x: -900, y: 230, width: 600, height: 400)))
    }

    @Test("a new drag keeps an earlier dismissal from hiding its overlay")
    func dragPreviewVisibility() throws {
        var visibility = DragPreviewVisibility()
        let initialShow = visibility.show()
        #expect(initialShow)
        let repeatedShow = visibility.show()
        #expect(!repeatedShow)
        let firstHide = visibility.hide()
        let first = try #require(firstHide)
        #expect(visibility.shouldFinishHiding(first))
        let repeatedHide = visibility.hide()
        #expect(repeatedHide == nil)
        let secondShow = visibility.show()
        #expect(secondShow)
        #expect(!visibility.shouldFinishHiding(first))
        let secondHide = visibility.hide()
        let second = try #require(secondHide)
        #expect(visibility.shouldFinishHiding(second))
        #expect(!visibility.shouldFinishHiding(first))
    }

    @Test("drag layouts include the basic layout and saved layouts")
    func dragLayouts() {
        let layout = DesignerLayout(
            id: UUID(), name: "Focus",
            resolution: DesignerResolution(width: 1920, height: 1080),
            zones: [DesignerZone.newZone(avoiding: [])]
        )
        let empty = DesignerLayout(id: UUID(), name: "Empty",
                                   resolution: layout.resolution, zones: [])
        let second = DesignerLayout(id: UUID(), name: "Other",
                                    resolution: layout.resolution, zones: [DesignerZone.newZone(avoiding: [])])
        #expect(WindowManager.magneticLayouts(saved: [], designerEnabled: true, showsOnlyCustomLayouts: true) == [.basic])
        #expect(WindowManager.magneticLayouts(saved: [empty], designerEnabled: true, showsOnlyCustomLayouts: true) == [.basic])
        #expect(WindowManager.magneticLayouts(saved: [layout], designerEnabled: false, showsOnlyCustomLayouts: true) == [.basic])
        #expect(WindowManager.magneticLayouts(saved: [layout, empty], designerEnabled: true, showsOnlyCustomLayouts: false) == [.basic, .custom(layout)])
        #expect(WindowManager.magneticLayouts(saved: [layout], designerEnabled: true, showsOnlyCustomLayouts: true) == [.custom(layout)])
        #expect(WindowManager.magneticLayouts(saved: [layout, second], designerEnabled: true, showsOnlyCustomLayouts: true) == [.custom(layout), .custom(second)])
    }

    @Test("drag preview uses Option by default and supports configured modifiers")
    func dragModifiers() {
        #expect(!WindowManager.magneticModifiersActive([]))
        #expect(!WindowManager.magneticModifiersActive(.control))
        #expect(WindowManager.magneticModifiersActive(.option))
        #expect(WindowManager.magneticModifiersActive([.control, .option]))
        #expect(!WindowManager.magneticModifiersActive([.control, .shift]))
        #expect(WindowManager.magneticModifiersActive([.control, .option, .shift]))
        #expect(!WindowManager.magneticModifiersActive(.option, enabled: false))
        #expect(WindowManager.magneticModifiersActive([.control, .option], required: [.control, .option]))
        #expect(WindowManager.magneticModifiersActive([.command, .shift], required: [.command, .shift]))
        #expect(!WindowManager.magneticModifiersActive(.command, required: [.command, .shift]))
        #expect(!WindowManager.magneticModifiersActive(.command, required: []))
    }

    @Test("pressing Shift advances drag layouts once and wraps")
    func shiftDragLayoutCycling() {
        let held: NSEvent.ModifierFlags = [.option, .shift]
        #expect(WindowManager.nextMagneticLayout(keyCode: 56, wasCycleDown: false, modifiers: held, current: 0, count: 2) == 1)
        #expect(WindowManager.nextMagneticLayout(keyCode: 60, wasCycleDown: false, modifiers: held, current: 1, count: 2) == 0)
        #expect(WindowManager.nextMagneticLayout(keyCode: 56, wasCycleDown: true, modifiers: held, current: 0, count: 2) == nil)
        #expect(WindowManager.nextMagneticLayout(keyCode: 56, wasCycleDown: true, modifiers: .option, current: 0, count: 2) == nil)
        #expect(WindowManager.nextMagneticLayout(keyCode: 56, wasCycleDown: false, modifiers: [.control, .shift], current: 0, count: 2) == nil)
        #expect(WindowManager.nextMagneticLayout(keyCode: 56, wasCycleDown: false, modifiers: held, current: 0, count: 1) == nil)
        #expect(WindowManager.nextMagneticLayout(keyCode: 59, wasCycleDown: false, modifiers: held, current: 0, count: 2) == nil)
        #expect(WindowManager.nextMagneticLayout(keyCode: 55, wasCycleDown: false, modifiers: [.shift, .command], required: [.shift], cycle: .command, current: 0, count: 2) == 1)
        #expect(WindowManager.nextMagneticLayout(keyCode: 54, wasCycleDown: false, modifiers: [.shift, .command], required: [.shift], cycle: .command, current: 0, count: 2) == 1)
    }

    @Test("connected displays match their current logical or pixel resolution and orientation")
    func displayResolutionMatching() {
        let display = DesignerDisplayInfo(
            id: "1", name: "Display",
            logical: DesignerResolution(width: 1080, height: 1920),
            pixels: DesignerResolution(width: 3840, height: 2160)
        )
        #expect(display.matches(DesignerResolution(width: 1080, height: 1920)))
        #expect(display.matches(DesignerResolution(width: 2160, height: 3840)))
        #expect(display.resolutions == [
            DesignerResolution(width: 1080, height: 1920),
            DesignerResolution(width: 2160, height: 3840)
        ])
        #expect(!display.matches(DesignerResolution(width: 3840, height: 2160)))
        #expect(!display.matches(DesignerResolution(width: 1440, height: 2560)))

        let noMode = DesignerDisplayInfo(id: "2", name: "Display",
                                         logical: DesignerResolution(width: 1920, height: 1080), pixels: nil)
        #expect(noMode.matches(DesignerResolution(width: 1920, height: 1080)))
        #expect(noMode.resolutions.count == 1)
        let sameMode = DesignerDisplayInfo(id: "3", name: "Display",
                                           logical: DesignerResolution(width: 1920, height: 1080),
                                           pixels: DesignerResolution(width: 1920, height: 1080))
        #expect(sameMode.resolutions.count == 1)
    }

    @Test("zone geometry scales to portrait and landscape usable bounds")
    func zoneGeometry() {
        let zone = DesignerZone(id: UUID(), x: 0.25, y: 0.1, width: 0.5, height: 0.8)
        #expect(zone.isValid)
        #expect(zone.frame(in: CGRect(x: -100, y: 50, width: 1200, height: 800))
            == CGRect(x: 200, y: 130, width: 600, height: 640))
        #expect(zone.frame(in: CGRect(x: 10, y: 20, width: 800, height: 1200))
            == CGRect(x: 210, y: 140, width: 400, height: 960))
    }

    @Test("zone movement and resizing use canvas dimensions and stay within bounds")
    func zoneAdjustment() {
        let zone = DesignerZone(id: UUID(), x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        let canvas = CGSize(width: 800, height: 400)
        let moved = zone.adjusted(translation: CGSize(width: 80, height: -40), canvasSize: canvas, resizing: false)
        #expect(abs(moved.x - 0.35) < 0.000001)
        #expect(abs(moved.y - 0.15) < 0.000001)
        #expect(moved.width == zone.width && moved.height == zone.height)
        let clamped = zone.adjusted(translation: CGSize(width: 1000, height: -1000), canvasSize: canvas, resizing: false)
        #expect(clamped.x == 0.5 && clamped.y == 0 && clamped.isValid)
        let resized = zone.adjusted(translation: CGSize(width: 1000, height: -1000), canvasSize: canvas, resizing: true)
        #expect(resized.width == 0.75 && resized.height == 0.05 && resized.isValid)
        #expect(zone.adjusted(translation: .zero, canvasSize: .zero, resizing: false) == zone)
    }

    @Test("quick grids create valid non-overlapping zones covering the canvas")
    func quickGrids() {
        let canvas = CGRect(x: 0, y: 0, width: 1, height: 1)
        for grid in DesignerGrid.allCases {
            let zones = grid.zones
            #expect(zones.allSatisfy { $0.isValid })
            #expect(Set(zones.map(\.id)).count == zones.count)
            #expect(Set(zones.compactMap(\.color)).count == zones.count)
            #expect(DesignerGrid.allCases.filter { $0.matches(zones) } == [grid])
            #expect(abs(zones.reduce(0.0) { $0 + $1.width * $1.height } - 1) < 0.000001)
            for (index, zone) in zones.enumerated() {
                for other in zones.dropFirst(index + 1) {
                    #expect(zone.frame(in: canvas).intersection(other.frame(in: canvas)).isEmpty)
                }
            }
        }
    }

    @Test("splitting a zone preserves its bounds and identity")
    func splitZone() throws {
        let zone = DesignerZone(id: UUID(), x: 0.2, y: 0.1, width: 0.6, height: 0.8)
        let vertical = try #require(zone.split(vertical: true))
        #expect(vertical[0].id == zone.id && vertical[1].id != zone.id)
        #expect(vertical[1].color != DesignerZoneColor.defaultColor(at: 0))
        #expect(abs(vertical[0].width - 0.3) < 0.000001)
        #expect(abs(vertical[1].x - 0.5) < 0.000001)
        let horizontal = try #require(zone.split(vertical: false))
        #expect(abs(horizontal[0].height - 0.4) < 0.000001)
        #expect(abs(horizontal[1].y - 0.5) < 0.000001)
        let narrow = DesignerZone(id: UUID(), x: 0, y: 0, width: 0.09, height: 1)
        #expect(narrow.split(vertical: true) == nil)
        #expect(narrow.split(vertical: false) != nil)
    }

    @Test("layout template export and import validate and merge")
    func layoutTemplateTransfer() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let defaultsName = "designer-transfer-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: defaultsName))
        defer { defaults.removePersistentDomain(forName: defaultsName) }
        let file = root.appendingPathComponent("designer.json")
        let manager = DesignerManager(store: DesignerStore(fileURL: file), defaults: defaults)
        manager.designerEnabled = true
        manager.showsOnlyCustomLayouts = true
        let layout = DesignerLayout(
            id: UUID(),
            name: "Focus",
            resolution: DesignerResolution(width: 1920, height: 1080),
            zones: [DesignerZone.newZone(avoiding: [])]
        )
        #expect(manager.update { $0.layouts.append(layout) })

        let exported = try manager.exportLayoutData()
        let envelope = try JSONDecoder().decode(DesignerLayoutExport.self, from: exported)
        #expect(envelope.format == "slotnr-layout-export")
        #expect(envelope.type == "layout-templates")
        #expect(envelope.layouts.count == 1)
        #expect(try manager.importLayoutData(exported) == 1)
        #expect(manager.configuration.layouts.count == 2)
        #expect(manager.configuration.layouts.last?.name == "Focus")

        #expect(throws: LayoutTransferError.invalidJSON) {
            try manager.importLayoutData(Data("not json".utf8))
        }

        #expect(throws: LayoutTransferError.unsupportedFormat) {
            try manager.importLayoutData(Data("{\"hello\":\"world\"}".utf8))
        }
    }

    @Test("custom-only snap controls follow the designer setting and saved layouts")
    func customOnlySnapControls() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let defaultsName = "designer-snap-controls-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: defaultsName))
        defer { defaults.removePersistentDomain(forName: defaultsName) }
        let manager = DesignerManager(store: DesignerStore(fileURL: root.appendingPathComponent("designer.json")), defaults: defaults)
        manager.designerEnabled = true
        manager.showsOnlyCustomLayouts = true
        #expect(!manager.usesCustomLayoutsOnly)

        let layout = DesignerLayout(
            id: UUID(), name: "Focus",
            resolution: DesignerResolution(width: 1920, height: 1080),
            zones: [DesignerZone.newZone(avoiding: [])]
        )
        #expect(manager.update { $0.layouts.append(layout) })
        #expect(manager.usesCustomLayoutsOnly)
        manager.showsOnlyCustomLayouts = false
        #expect(!manager.usesCustomLayoutsOnly)
        manager.showsOnlyCustomLayouts = true
        manager.designerEnabled = false
        #expect(!manager.usesCustomLayoutsOnly)
    }

    @Test("clearing designer layouts persists an empty list and discards drafts")
    func clearAllDesignerLayouts() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let defaultsName = "designer-clear-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: defaultsName))
        defer { defaults.removePersistentDomain(forName: defaultsName) }
        let file = root.appendingPathComponent("designer.json")
        let manager = DesignerManager(store: DesignerStore(fileURL: file), defaults: defaults)
        manager.designerEnabled = true
        manager.showsOnlyCustomLayouts = true
        let layout = DesignerLayout(
            id: UUID(),
            name: "Focus",
            resolution: DesignerResolution(width: 1920, height: 1080),
            zones: [DesignerZone.newZone(avoiding: [])]
        )
        #expect(manager.update { $0.layouts.append(layout) })
        manager.editDraft(layout.id) { $0.name = "Unsaved draft" }

        #expect(manager.clearAllLayouts())
        #expect(manager.configuration.layouts.isEmpty)
        #expect(manager.drafts.isEmpty)
        #expect(manager.designerEnabled)
        #expect(manager.showsOnlyCustomLayouts)
        #expect(try DesignerStore(fileURL: file).load().layouts.isEmpty)
    }

    @Test("draft edits remain separate until saved and survive save errors")
    func draftSaving() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let defaultsName = "designer-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: defaultsName))
        defer { defaults.removePersistentDomain(forName: defaultsName) }
        let file = root.appendingPathComponent("designer.json")
        let manager = DesignerManager(store: DesignerStore(fileURL: file), defaults: defaults)
        let zone = DesignerZone.newZone(avoiding: [])
        let newColor = DesignerZoneColor(red: 12, green: 34, blue: 56)
        let original = DesignerLayout(id: UUID(), name: "Original",
                                      resolution: DesignerResolution(width: 1920, height: 1080), zones: [zone])
        #expect(manager.update { $0.layouts.append(original) })
        manager.editDraft(original.id) {
            $0.name = "Draft"
            $0.zones[0].color = newColor
        }
        #expect(manager.configuration.layouts.first?.name == "Original")
        #expect(manager.layoutForEditing(original.id)?.name == "Draft")
        let beforeSave = try DesignerStore(fileURL: file).load()
        #expect(beforeSave.layouts.first?.name == "Original")
        #expect(beforeSave.layouts.first?.zones.first?.color == zone.color)
        #expect(manager.saveDraft(original.id))
        #expect(manager.drafts[original.id] == nil)
        #expect(try DesignerStore(fileURL: file).load().layouts.first?.name == "Draft")
        #expect(try DesignerStore(fileURL: file).load().layouts.first?.zones.first?.color == newColor)
        manager.editDraft(original.id) { $0.name = " " }
        #expect(!manager.saveDraft(original.id))
        #expect(manager.layoutForEditing(original.id)?.name == " ")
        #expect(try DesignerStore(fileURL: file).load().layouts.first?.name == "Draft")

        let second = DesignerLayout(id: UUID(), name: "Second", resolution: original.resolution, zones: [zone])
        #expect(manager.update { $0.layouts.append(second) })
        #expect(manager.moveLayout(original.id, to: second.id))
        #expect(try DesignerStore(fileURL: file).load().layouts.map(\.id) == [second.id, original.id])
        #expect(manager.moveLayout(original.id, to: second.id))
        #expect(manager.configuration.layouts.map(\.id) == [original.id, second.id])
        #expect(!manager.moveLayout(original.id, to: original.id))
    }

    @Test("new zones use available space before overlapping existing zones")
    func newZonePlacement() {
        let left = DesignerZone(id: UUID(), x: 0, y: 0, width: 0.5, height: 1)
        let right = DesignerZone.newZone(avoiding: [left])
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        #expect(right.isValid)
        #expect(right.color != DesignerZoneColor.defaultColor(at: 0))
        #expect(right.frame(in: unit).intersection(left.frame(in: unit)).isEmpty)

        let bottomRight = DesignerZone.newZone(avoiding: [left, right])
        #expect(bottomRight.isValid)
        #expect([left, right].allSatisfy { bottomRight.frame(in: unit).intersection($0.frame(in: unit)).isEmpty })

        let full = DesignerZone(id: UUID(), x: 0, y: 0, width: 1, height: 1)
        let overlapping = DesignerZone.newZone(avoiding: [full])
        #expect(overlapping.isValid)
        #expect(overlapping.id != full.id)
    }

    @Test("custom zone gaps never enlarge a narrow zone")
    func gapGeometry() {
        let zone = DesignerZone(id: UUID(), x: 0, y: 0, width: 0.01, height: 1)
        let bounds = CGRect(x: 100, y: 50, width: 1000, height: 800)
        let target = zone.targetFrame(in: bounds, gap: 20)
        #expect(target.width > 0 && target.width <= 10)
        #expect(bounds.contains(target))
        #expect(target.height == 760)
    }

    @Test("per-layout gaps persist independently and old layouts keep the global gap")
    func layoutGaps() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = root.appendingPathComponent("designer.json")
        let first = UUID()
        let second = UUID()
        let zone = UUID()
        let oldData = Data("""
        {"version":2,"layouts":[{"id":"\(first)","name":"One","resolution":{"width":1000,"height":800},"zones":[{"id":"\(zone)","x":0,"y":0,"width":0.5,"height":1}]},{"id":"\(second)","name":"Two","resolution":{"width":1000,"height":800},"zones":[]}]}
        """.utf8)
        try oldData.write(to: file)
        let store = DesignerStore(fileURL: file)
        var config = try store.load()
        #expect(config.layouts[0].gap == nil)
        #expect(config.layouts[0].zones[0].color == DesignerZoneColor.defaultColor(at: 0))
        #expect(try Data(contentsOf: file) == oldData)
        #expect(config.layouts[0].effectiveGap(defaultGap: 16) == 16)
        config.layouts[0].gap = 10
        config.layouts[1].gap = 0
        try store.save(config)
        #expect(try Data(contentsOf: root.appendingPathComponent("designer.v2-backup.json")) == oldData)
        let reloaded = try store.load()
        #expect(reloaded.layouts[0].effectiveGap(defaultGap: 16) == 10)
        #expect(reloaded.layouts[1].effectiveGap(defaultGap: 16) == 0)
        config.layouts[0].gap = 65
        #expect(throws: DesignerConfiguration.ValidationError.invalidContents) { try store.save(config) }
        #expect(try store.load() == reloaded)
    }

    @Test("preview uses the same gap geometry as snapping")
    func previewGapGeometry() {
        let zone = DesignerZone(id: UUID(), x: 0, y: 0, width: 0.5, height: 1)
        let resolution = DesignerResolution(width: 1000, height: 800)
        let preview = CGRect(x: 0, y: 0, width: 500, height: 400)
        #expect(zone.previewFrame(in: preview, resolution: resolution, gap: 10)
                == CGRect(x: 5, y: 5, width: 242.5, height: 390))
        #expect(zone.previewFrame(in: preview, resolution: resolution, gap: 0)
                == CGRect(x: 0, y: 0, width: 250, height: 400))
        #expect(zone.targetSize(resolution: resolution, gap: 10) == CGSize(width: 485, height: 780))
        #expect(zone.targetSize(resolution: DesignerResolution(width: 800, height: 1000), gap: 0)
                == CGSize(width: 400, height: 1000))
    }

    @Test("multiple layouts for a resolution round trip and invalid dimensions are rejected")
    func persistence() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = DesignerStore(fileURL: root.appendingPathComponent("designer.json"))
        var config = try store.load()
        let zone = DesignerZone(id: UUID(), x: 0, y: 0, width: 0.5, height: 1)
        let resolution = DesignerResolution(width: 1080, height: 1920)
        config.layouts = [
            DesignerLayout(id: UUID(), name: "One", resolution: resolution, zones: [zone]),
            DesignerLayout(id: UUID(), name: "Two", resolution: resolution, zones: [])
        ]
        try store.save(config)
        #expect(try store.load() == config)
        config.layouts[0].zones[0].color = DesignerZoneColor(red: 256, green: 0, blue: 0)
        #expect(throws: DesignerConfiguration.ValidationError.invalidContents) { try store.save(config) }
        config.layouts[0].zones[0].color = nil
        config.layouts[0].resolution.width = 0
        #expect(throws: DesignerConfiguration.ValidationError.invalidContents) { try store.save(config) }
        #expect(try store.load().layouts.count == 2)
    }

    @Test("profile-based layouts migrate without losing zones and keep a backup")
    func migrateLegacy() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let profile = UUID()
        let layout = UUID()
        let zone = UUID()
        let json = """
        {"version":1,"profiles":[{"id":"\(profile)","name":"Work","displays":[{"id":"screen","name":"Display","width":1080,"height":1920}]}],"layouts":[{"id":"\(layout)","name":"Tall","profileID":"\(profile)","displayID":"screen","zones":[{"id":"\(zone)","x":0,"y":0,"width":1,"height":0.5}]}]}
        """
        let file = root.appendingPathComponent("designer.json")
        let data = Data(json.utf8)
        try data.write(to: file)
        let store = DesignerStore(fileURL: file)
        let config = try store.load()
        #expect(config.layouts.first?.id == layout)
        #expect(config.layouts.first?.resolution == DesignerResolution(width: 1080, height: 1920))
        #expect(config.layouts.first?.zones.first?.id == zone)
        #expect(try Data(contentsOf: file) == data)
        try store.save(config)
        #expect(try Data(contentsOf: root.appendingPathComponent("designer.v1-backup.json")) == data)
        #expect(try store.load() == config)
    }

    @Test("legacy layouts with missing monitor metadata are not overwritten")
    func missingLegacyMonitor() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = root.appendingPathComponent("designer.json")
        let legacy = Data("""
        {"version":1,"profiles":[],"layouts":[{"id":"\(UUID())","name":"Layout","profileID":"\(UUID())","displayID":"missing","zones":[]}]}
        """.utf8)
        try legacy.write(to: file)
        let store = DesignerStore(fileURL: file)
        #expect(throws: DesignerConfiguration.ValidationError.invalidContents) { try store.load() }
        #expect(try Data(contentsOf: file) == legacy)
    }

    @Test("legacy migration refuses to overwrite a different backup")
    func backupConflict() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = root.appendingPathComponent("designer.json")
        let legacy = Data("{\"version\":1,\"profiles\":[],\"layouts\":[]}".utf8)
        let backup = root.appendingPathComponent("designer.v1-backup.json")
        let other = Data("previous backup".utf8)
        try legacy.write(to: file)
        try other.write(to: backup)
        let store = DesignerStore(fileURL: file)
        let config = try store.load()
        #expect(throws: DesignerStore.StoreError.backupConflict) { try store.save(config) }
        #expect(try Data(contentsOf: file) == legacy)
        #expect(try Data(contentsOf: backup) == other)
    }

    @Test("unsupported and externally modified files are not overwritten")
    func protectsFiles() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = root.appendingPathComponent("designer.json")
        let future = Data("{\"version\":4,\"layouts\":[]}".utf8)
        try future.write(to: file)
        let store = DesignerStore(fileURL: file)
        #expect(throws: DesignerConfiguration.ValidationError.unsupportedVersion(4)) { try store.load() }
        #expect(try Data(contentsOf: file) == future)
        let first = DesignerStore(fileURL: root.appendingPathComponent("another.json"))
        let second = DesignerStore(fileURL: root.appendingPathComponent("another.json"))
        let config = try first.load()
        _ = try second.load()
        try first.save(config)
        #expect(throws: DesignerStore.StoreError.changedExternally) { try second.save(config) }
    }
}
