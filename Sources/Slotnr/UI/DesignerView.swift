import SwiftUI

struct DesignerView: View {
    @ObservedObject private var manager = DesignerManager.shared
    @ObservedObject private var localization = LocalizationManager.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var chipNamespace
    @Binding var selectedLayoutID: UUID?
    let availableWidth: CGFloat
    let availableHeight: CGFloat
    @State private var selectedZoneID: UUID?
    @State private var confirmsDeletion = false
    @State private var widthText = "1920"
    @State private var heightText = "1080"
    @State private var customPreset = false
    @State private var displays: [DesignerDisplayInfo] = []
    @State private var selectedDisplayID: String?
    @State private var gapDraft: Double?
    @State private var adjustingGap = false

    private let presets = [
        DesignerResolution(width: 1280, height: 720),
        DesignerResolution(width: 1920, height: 1080),
        DesignerResolution(width: 2560, height: 1440),
        DesignerResolution(width: 3440, height: 1440),
        DesignerResolution(width: 3840, height: 2160)
    ]

    private var layout: DesignerLayout? {
        selectedLayoutID.flatMap { manager.layoutForEditing($0) }
    }

    private var resolution: DesignerResolution? {
        guard let width = Int(widthText), let height = Int(heightText) else { return nil }
        let value = DesignerResolution(width: width, height: height)
        return value.isValid ? value : nil
    }

    private var presetSelection: DesignerResolution? {
        guard !customPreset, let resolution else { return nil }
        let landscape = DesignerResolution(width: max(resolution.width, resolution.height), height: min(resolution.width, resolution.height))
        return presets.contains(landscape) ? landscape : nil
    }

    private var selectedDisplay: DesignerDisplayInfo? {
        displays.first { $0.id == selectedDisplayID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(localization.localizedString("designer.tab", default: "Designer"))
                .font(.system(size: 13.5, weight: .semibold))
            if let error = manager.error {
                Text(localization.localizedString("designer.storageError", default: "Designer data could not be loaded or saved: %@", error.localizedDescription))
                    .foregroundColor(.red)
            }
            if availableWidth >= 820 {
                HStack(alignment: .top, spacing: 14) {
                    setupControls
                        .frame(width: 310)
                    editorContent
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            } else {
                if availableWidth >= 500 && !displays.isEmpty {
                    HStack(alignment: .top, spacing: 14) {
                        monitorSection
                            .frame(width: 180, alignment: .topLeading)
                        resolutionCard
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                } else {
                    setupControls
                }
                editorContent
            }
        }
        .buttonStyle(DesignerButtonStyle())
        .tint(.slotnrBlue)
        .onChange(of: selectedLayoutID) { _ in syncSelection() }
        .onChange(of: resolution) { value in
            if let display = selectedDisplay, value.map({ display.matches($0) }) != true {
                selectedDisplayID = nil
            }
        }
        .onChange(of: layout?.zones.map(\.id) ?? []) { ids in
            if !ids.contains(where: { $0 == selectedZoneID }) { selectedZoneID = ids.first }
        }
        .onAppear {
            syncSelection()
            displays = DesignerDisplayManager.connectedDisplays()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            displays = DesignerDisplayManager.connectedDisplays()
            if let id = selectedDisplayID, !displays.contains(where: { display in
                display.id == id && resolution.map { display.matches($0) } == true
            }) {
                selectedDisplayID = nil
            }
        }
        .alert(localization.localizedString("designer.deleteLayout", default: "Delete layout"), isPresented: $confirmsDeletion) {
            Button(localization.localizedString("common.cancel", default: "Cancel"), role: .cancel) {}
            Button(localization.localizedString("common.delete", default: "Delete"), role: .destructive) {
                let id = selectedLayoutID
                if manager.update({ $0.layouts.removeAll { $0.id == id } }) {
                    if let id { manager.discardDraft(id) }
                    selectedLayoutID = manager.configuration.layouts.first?.id
                }
            }
        } message: {
            Text(localization.localizedString("designer.deleteLayoutConfirm", default: "Delete this saved layout?"))
        }
    }

    private var setupControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !displays.isEmpty {
                monitorSection
            }
            resolutionCard
        }
    }

    @ViewBuilder
    private var editorContent: some View {
        if let layout {
            editorCard(layout)
        } else if let resolution {
            VStack(alignment: .leading, spacing: 10) {
                createLayoutButton
                SequoiaWallpaperView()
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .aspectRatio(resolution.aspectRatio, contentMode: .fit)
                    .frame(maxWidth: 650, maxHeight: previewHeight)
            }
        }
    }

    private var previewHeight: CGFloat {
        min(260, max(140, availableHeight * 0.3))
    }

    private var monitorSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Text(localization.localizedString("designer.monitors", default: "Connected monitors"))
                    .font(.system(size: 12.5, weight: .semibold))
                Text("\(displays.count)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.slotnrSubtleSurface(colorScheme), in: Capsule())
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(displays) { display in
                        monitorCard(display)
                    }
                }
                .padding(2)
            }
            if let display = selectedDisplay, display.resolutions.count > 1 {
                Picker(localization.localizedString("designer.resolution", default: "Resolution"), selection: Binding(
                    get: { resolution.flatMap { display.matches($0) ? $0 : nil } ?? display.resolutions[0] },
                    set: { selectResolution($0) }
                )) {
                    ForEach(Array(display.resolutions.enumerated()), id: \.element) { index, value in
                        let label = index == 0
                            ? localization.localizedString("designer.displayPoints", default: "Points")
                            : localization.localizedString("designer.displayPixels", default: "Pixels")
                        Text("\(value.width) × \(value.height) · \(label)").tag(value)
                    }
                }
            }
        }
    }

    private func monitorCard(_ display: DesignerDisplayInfo) -> some View {
        let isSelected = selectedDisplayID == display.id
        let current = display.resolutions[0]
        return Button {
            selectedDisplayID = display.id
            selectResolution(current)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                        .accessibilityHidden(true)
                    Text(display.name)
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                Text("\(current.width) × \(current.height)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
            }
            .padding(10)
            .frame(width: 170, alignment: .leading)
            .background(Color.slotnrCardBg(colorScheme),
                        in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.slotnrBlue : Color.slotnrBorder(colorScheme), lineWidth: isSelected ? 1.8 : 1))
            .shadow(color: isSelected ? Color.slotnrBlue.opacity(0.14) : Color.black.opacity(colorScheme == .dark ? 0.18 : 0.04),
                    radius: isSelected ? 6 : 2, x: 0, y: 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(localization.localizedString("designer.connected", default: "Connected"))
        .help(localization.localizedString("designer.connected", default: "Connected"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func selectResolution(_ value: DesignerResolution) {
        customPreset = false
        widthText = String(value.width)
        heightText = String(value.height)
        if let layout {
            manager.editDraft(layout.id) { $0.resolution = value }
        }
    }

    private var resolutionCard: some View {
        designerCard {
            HStack(spacing: 8) {
                Label(localization.localizedString("designer.resolution", default: "Resolution"), systemImage: "display")
                    .font(.system(size: 12.5, weight: .semibold))
                    .fixedSize()
                Spacer(minLength: 0)
                if let resolution {
                    let matchingDisplays = displays.filter { $0.matches(resolution) }
                    if matchingDisplays.count == 1, let display = matchingDisplays.first {
                        Label(display.name, systemImage: "display")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.slotnrBlue)
                            .lineLimit(1)
                            .help(display.name)
                    } else if !matchingDisplays.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(matchingDisplays) { display in
                                    Label(display.name, systemImage: "display")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(.slotnrBlue)
                                        .lineLimit(1)
                                        .help(display.name)
                                }
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 280)
                    }
                }
            }
            Divider()
            Picker(localization.localizedString("designer.resolution", default: "Resolution"), selection: Binding(
                get: { presetSelection },
                set: { preset in
                    guard let preset else {
                        customPreset = true
                        return
                    }
                    customPreset = false
                    let portrait = (resolution?.width ?? 1) < (resolution?.height ?? 1)
                    widthText = String(portrait ? preset.height : preset.width)
                    heightText = String(portrait ? preset.width : preset.height)
                }
            )) {
                Text(localization.localizedString("designer.customResolution", default: "Custom")).tag(nil as DesignerResolution?)
                ForEach(presets, id: \.self) { preset in
                    let portrait = (resolution?.width ?? 1) < (resolution?.height ?? 1)
                    Text("\(portrait ? preset.height : preset.width) × \(portrait ? preset.width : preset.height)").tag(Optional(preset))
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack {
                    resolutionFields
                    orientationButtons
                }
                VStack(alignment: .leading, spacing: 8) {
                    resolutionFields
                    orientationButtons
                }
            }
            if resolution == nil {
                Text(localization.localizedString("designer.invalidResolution", default: "Enter a width and height from 1 to 65535."))
                    .foregroundColor(.red)
                    .font(.caption)
            }
        }
    }

    private var nextLayoutName: String {
        let taken = Set(manager.configuration.layouts.map { manager.layoutForEditing($0.id)?.name ?? $0.name })
        var number = manager.configuration.layouts.count + 1
        while true {
            let name = localization.localizedString("designer.defaultLayoutName", default: "Layout %@", number)
            if !taken.contains(name) { return name }
            number += 1
        }
    }

    private var createLayoutButton: some View {
        Button {
            guard let resolution else { return }
            let newLayout = DesignerLayout(
                id: UUID(), name: nextLayoutName,
                resolution: resolution,
                zones: [DesignerZone(id: UUID(), x: 0, y: 0, width: 0.5, height: 1,
                                     color: DesignerZoneColor.defaultColor(at: 0))],
                gap: settings.windowGapPadding.rawValue
            )
            if manager.update({ $0.layouts.append(newLayout) }) {
                selectedLayoutID = newLayout.id
            }
        } label: {
            Label(localization.localizedString("designer.createLayout", default: "Create layout"), systemImage: "plus")
        }
        // Save is the primary action once there is a layout to edit.
        .buttonStyle(DesignerButtonStyle(emphasis: layout == nil ? .primary : .secondary))
        .fixedSize(horizontal: true, vertical: false)
        .disabled(!manager.isWritable || resolution == nil)
    }

    private var resolutionFields: some View {
        HStack {
            TextField(localization.localizedString("designer.resolutionWidth", default: "Width"), text: $widthText)
                .textFieldStyle(.roundedBorder)
            Text("×")
            TextField(localization.localizedString("designer.resolutionHeight", default: "Height"), text: $heightText)
                .textFieldStyle(.roundedBorder)
        }
        .frame(minWidth: 120)
    }

    private var orientationButtons: some View {
        HStack {
            Button(localization.localizedString("orientation.landscape", default: "Landscape")) {
                if let resolution, resolution.width < resolution.height {
                    (widthText, heightText) = (heightText, widthText)
                }
            }
            Button(localization.localizedString("orientation.portrait", default: "Portrait")) {
                if let resolution, resolution.width > resolution.height {
                    (widthText, heightText) = (heightText, widthText)
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func editorCard(_ layout: DesignerLayout) -> some View {
        designerCard {
            HStack(spacing: 8) {
                Image(systemName: "pencil.and.ruler")
                    .foregroundColor(.slotnrBlue)
                TextField(localization.localizedString("designer.layoutName", default: "Layout name"), text: Binding(
                    get: { layout.name },
                    set: { value in manager.editDraft(layout.id) { $0.name = value } }
                ))
                .textFieldStyle(.roundedBorder)
                .disabled(!manager.isWritable)
                Text("\(layout.resolution.width) × \(layout.resolution.height)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    guard let resolution else { return }
                    manager.editDraft(layout.id) { $0.resolution = resolution }
                } label: {
                    Label(localization.localizedString("designer.updateResolution", default: "Update resolution"), systemImage: "checkmark")
                }
                .disabled(!manager.isWritable || resolution == nil || resolution == layout.resolution)
            }
            layoutActions(layout)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: 12) {
                    quickGrids(layout)
                    Spacer(minLength: 0)
                    gapSlider(layout)
                }
                VStack(alignment: .leading, spacing: 8) {
                    quickGrids(layout)
                    gapSlider(layout)
                }
            }
            DesignerZoneCanvas(layout: layout, resolution: resolution ?? layout.resolution,
                               gap: displayedGap(layout), selectedZoneID: $selectedZoneID,
                               split: { id in splitZone(layout, id: id, vertical: true) }) { zone in
                manager.editDraft(layout.id) { draft in
                    guard let index = draft.zones.firstIndex(where: { $0.id == zone.id }) else { return }
                    draft.zones[index] = zone
                }
            }
            .frame(maxWidth: 650, maxHeight: previewHeight)
            .frame(maxWidth: .infinity)
            .disabled(!manager.isWritable)
            Text(localization.localizedString("designer.dragHint", default: "Click a zone to select it. Drag to move it, drag its corner to resize, or double-click to split vertically."))
                .font(.system(size: 11)).foregroundColor(.secondary)
            zoneOptions(layout)
        }
    }

    private var zoneAnimation: Animation? {
        reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.82)
    }

    private func zoneOptions(_ layout: DesignerLayout) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if !layout.zones.isEmpty {
                zoneChips(layout)
            }
            zoneEditingActions(layout)
                .disabled(!manager.isWritable)
            if let index = layout.zones.firstIndex(where: { $0.id == selectedZoneID }) {
                let zone = layout.zones[index]
                let dimensions = designerZoneDimensions(zone, resolution: resolution ?? layout.resolution,
                                                        gap: displayedGap(layout), localization: localization)
                Divider()
                HStack(alignment: .top, spacing: 12) {
                    DesignerZoneColorEditor(zone: zone, index: index) { updated in
                        manager.editDraft(layout.id) { draft in
                            guard let index = draft.zones.firstIndex(where: { $0.id == zone.id }) else { return }
                            draft.zones[index].color = updated
                        }
                    }
                    .id(zone.id)
                    .disabled(!manager.isWritable)
                    Spacer(minLength: 0)
                    Text(localization.localizedString("designer.zoneSize", default: "Window size after gap: %@", dimensions))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                }
                DesignerZonePrecisionEditor(zone: zone) { updated in
                    manager.editDraft(layout.id) { draft in
                        guard let index = draft.zones.firstIndex(where: { $0.id == zone.id }) else { return }
                        draft.zones[index] = updated
                    }
                }
                .disabled(!manager.isWritable)
                .transition(.opacity)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.slotnrSubtleSurface(colorScheme), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.slotnrBorder(colorScheme), lineWidth: 1))
    }

    private func zoneChips(_ layout: DesignerLayout) -> some View {
        HStack(spacing: 8) {
            Text(localization.localizedString("designer.editZone", default: "Edit zone"))
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
                .fixedSize()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(Array(layout.zones.enumerated()), id: \.element.id) { index, zone in
                        let isSelected = selectedZoneID == zone.id
                        Button {
                            withAnimation(zoneAnimation) { selectedZoneID = zone.id }
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(designerZoneColor(zone, index: index))
                                    .frame(width: 8, height: 8)
                                Text(localization.localizedString("designer.zoneNumber", default: "Zone %@", index + 1))
                                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            }
                            .padding(.horizontal, 9)
                            .frame(height: 26)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(Color.slotnrCardBg(colorScheme))
                                        .overlay(Capsule().stroke(Color.slotnrBlue, lineWidth: 1.5))
                                        .matchedGeometryEffect(id: "selectedZone", in: chipNamespace)
                                }
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(2)
            }
        }
    }

    private func layoutActions(_ layout: DesignerLayout) -> some View {
        let isUnsaved = manager.drafts[layout.id] != nil
        let saveButton = Button {
            manager.saveDraft(layout.id)
        } label: {
            Label(localization.localizedString("designer.saveChanges", default: "Save changes"), systemImage: "square.and.arrow.down")
        }
        .buttonStyle(DesignerButtonStyle(emphasis: .primary))
        .disabled(!manager.isWritable || !isUnsaved
                  || layout.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

        return VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    createLayoutButton
                    saveButton
                    deleteLayoutButton.disabled(!manager.isWritable)
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 8) {
                    createLayoutButton
                    saveButton
                    deleteLayoutButton.disabled(!manager.isWritable)
                }
            }
            HStack(spacing: 4) {
                if isUnsaved {
                    Circle().fill(Color.orange).frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(localization.localizedString("designer.unsavedChanges", default: "Unsaved changes"))
                        .font(.system(size: 10, weight: .medium))
                }
                Text(localization.localizedString("designer.draftHint", default: "Changes remain unsaved until you save them and are lost when you quit."))
                    .font(.system(size: 10))
            }
            .foregroundColor(.secondary)
            .animation(zoneAnimation, value: isUnsaved)
        }
    }

    private func zoneEditingActions(_ layout: DesignerLayout) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                addZoneButton(layout)
                splitButton(layout, vertical: true)
                splitButton(layout, vertical: false)
                removeZoneButton(layout)
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    addZoneButton(layout)
                    removeZoneButton(layout)
                }
                HStack(spacing: 6) {
                    splitButton(layout, vertical: true)
                    splitButton(layout, vertical: false)
                }
            }
        }
    }

    private func addZoneButton(_ layout: DesignerLayout) -> some View {
        Button {
            let zone = DesignerZone.newZone(avoiding: layout.zones)
            withAnimation(zoneAnimation) {
                manager.editDraft(layout.id) { $0.zones.append(zone) }
                selectedZoneID = zone.id
            }
        } label: {
            Label(localization.localizedString("designer.addZone", default: "Add zone"), systemImage: "plus")
        }
    }

    private func splitButton(_ layout: DesignerLayout, vertical: Bool) -> some View {
        Button(vertical
               ? localization.localizedString("designer.splitVertical", default: "Split V")
               : localization.localizedString("designer.splitHorizontal", default: "Split H")) {
            splitSelectedZone(layout, vertical: vertical)
        }
        .disabled(layout.zones.first(where: { $0.id == selectedZoneID })?.split(vertical: vertical) == nil)
    }

    private func removeZoneButton(_ layout: DesignerLayout) -> some View {
        Button {
            withAnimation(zoneAnimation) {
                manager.editDraft(layout.id) { $0.zones.removeAll { $0.id == selectedZoneID } }
            }
        } label: {
            Label(localization.localizedString("designer.removeSelectedZone", default: "Remove zone"), systemImage: "minus")
        }
        .buttonStyle(DesignerButtonStyle(emphasis: .destructive))
        .disabled(selectedZoneID == nil)
    }

    private var deleteLayoutButton: some View {
        Button {
            confirmsDeletion = true
        } label: {
            Label(localization.localizedString("designer.deleteLayout", default: "Delete layout"), systemImage: "trash")
        }
        .buttonStyle(DesignerButtonStyle(emphasis: .destructive))
    }

    private func splitSelectedZone(_ layout: DesignerLayout, vertical: Bool) {
        guard let id = selectedZoneID else { return }
        splitZone(layout, id: id, vertical: vertical)
    }

    private func splitZone(_ layout: DesignerLayout, id: UUID, vertical: Bool) {
        withAnimation(zoneAnimation) {
            manager.editDraft(layout.id) { draft in
                guard let index = draft.zones.firstIndex(where: { $0.id == id }),
                      var split = draft.zones[index].split(vertical: vertical) else { return }
                split[1].color = DesignerZoneColor.nextColor(avoiding: draft.zones)
                draft.zones.replaceSubrange(index...index, with: split)
            }
        }
    }

    private func quickGrids(_ layout: DesignerLayout) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(localization.localizedString("designer.quickGrid", default: "Quick grid"))
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
            HStack(spacing: 6) {
                ForEach(DesignerGrid.allCases, id: \.self) { grid in
                    DesignerGridTile(grid: grid, title: gridTitle(grid), isActive: grid.matches(layout.zones)) {
                        let zones = grid.zones
                        withAnimation(zoneAnimation) {
                            manager.editDraft(layout.id) { $0.zones = zones }
                            selectedZoneID = zones.first?.id
                        }
                    }
                }
            }
        }
        .disabled(!manager.isWritable)
    }

    private func gridTitle(_ grid: DesignerGrid) -> String {
        switch grid {
        case .halves: return "50 / 50"
        case .thirds: return localization.localizedString("designer.thirds", default: "Thirds")
        case .centerWide: return "25 / 50 / 25"
        case .asymmetric: return "65 / 35"
        case .quarters: return "2 × 2"
        }
    }

    private func displayedGap(_ layout: DesignerLayout) -> Int {
        gapDraft.map { Int($0.rounded()) } ?? layout.effectiveGap(defaultGap: settings.windowGapPadding.rawValue)
    }

    private func saveGap(_ gap: Int, for layout: DesignerLayout) {
        guard gap != layout.gap else { return }
        manager.editDraft(layout.id) { $0.gap = gap }
    }

    private func gapSlider(_ layout: DesignerLayout) -> some View {
        let label = localization.localizedString("designer.gap", default: "Gap")
        return HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
            Slider(value: Binding(
                get: { Double(displayedGap(layout)) },
                set: { value in
                    gapDraft = value
                    if !adjustingGap {
                        saveGap(Int(value.rounded()), for: layout)
                        gapDraft = nil
                    }
                }
            ), in: Double(DesignerLayout.gapRange.lowerBound)...Double(DesignerLayout.gapRange.upperBound)) { editing in
                adjustingGap = editing
                if !editing, let gapDraft {
                    saveGap(Int(gapDraft.rounded()), for: layout)
                    self.gapDraft = nil
                }
            }
            .frame(width: 110)
            .accessibilityLabel(label)
            Text(localization.localizedString("designer.gapValue", default: "%@ px", displayedGap(layout)))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.secondary)
                .fixedSize()
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color.slotnrSubtleSurface(colorScheme), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.slotnrBorder(colorScheme), lineWidth: 1))
        .disabled(!manager.isWritable)
    }

    private func designerCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10, content: content)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.slotnrCardBg(colorScheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.slotnrBorder(colorScheme), lineWidth: 1))
    }

    private func syncSelection() {
        gapDraft = nil
        adjustingGap = false
        selectedDisplayID = nil
        selectedZoneID = layout?.zones.first?.id
        if let resolution = layout?.resolution {
            customPreset = false
            widthText = String(resolution.width)
            heightText = String(resolution.height)
        }
    }
}

private struct DesignerGridTile: View {
    let grid: DesignerGrid
    let title: String
    let isActive: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                GeometryReader { geometry in
                    ForEach(Array(grid.zones.enumerated()), id: \.offset) { _, zone in
                        let frame = zone.frame(in: CGRect(origin: .zero, size: geometry.size)).insetBy(dx: 1, dy: 1)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(isActive || isHovered ? Color.slotnrBlue : Color.secondary.opacity(0.45))
                            .frame(width: frame.width, height: frame.height)
                            .position(x: frame.midX, y: frame.midY)
                    }
                }
                .frame(width: 34, height: 20)
                .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 9.5, weight: isActive ? .semibold : .medium))
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.horizontal, 7)
            .frame(minWidth: 54, minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isActive ? Color.slotnrBlue.opacity(0.1) : Color.slotnrSubtleSurface(colorScheme)))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isActive ? Color.slotnrBlue : Color.slotnrBorder(colorScheme), lineWidth: isActive ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(y: isHovered && !reduceMotion ? -2 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isHovered)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

private struct DesignerButtonStyle: ButtonStyle {
    enum Emphasis {
        case primary, secondary, destructive
    }

    var emphasis: Emphasis = .secondary
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isPrimary = emphasis == .primary
        let foreground: Color = isPrimary ? .white : (emphasis == .destructive ? .red : .primary)
        let background: Color = isPrimary ? .slotnrBlue : .slotnrSubtleSurface(colorScheme)
        return configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(foreground)
            .padding(.horizontal, 9)
            .frame(minHeight: 28)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isPrimary ? Color.clear : Color.slotnrBorder(colorScheme), lineWidth: 1)
            )
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct DesignerZonePrecisionEditor: View {
    let zone: DesignerZone
    let save: (DesignerZone) -> Void
    @ObservedObject private var localization = LocalizationManager.shared

    var body: some View {
        Grid(horizontalSpacing: 16, verticalSpacing: 6) {
            GridRow {
                slider("designer.horizontal", "Horizontal position: %@", value: zone.x,
                       track: 0...1, maximum: 1 - zone.width) { $0.x = $1 }
                slider("designer.vertical", "Vertical position: %@", value: zone.y,
                       track: 0...1, maximum: 1 - zone.height) { $0.y = $1 }
            }
            GridRow {
                slider("designer.width", "Width: %@", value: zone.width,
                       track: 0.05...1, maximum: 1 - zone.x) { $0.width = $1 }
                slider("designer.height", "Height: %@", value: zone.height,
                       track: 0.05...1, maximum: 1 - zone.y) { $0.height = $1 }
            }
        }
    }

    // The track stays fixed so the thumb matches the percentage; the value stops at the screen edge.
    private func slider(
        _ key: String, _ fallback: String, value: Double, track: ClosedRange<Double>, maximum: Double,
        update: @escaping (inout DesignerZone, Double) -> Void
    ) -> some View {
        let title = localization.localizedString(key, default: fallback, "\(Int((value * 100).rounded()))%")
        return VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11).monospacedDigit())
                .accessibilityHidden(true)
            Slider(value: Binding(get: { value }, set: { newValue in
                let limited = max(track.lowerBound, min((newValue * 100).rounded() / 100, maximum))
                guard limited != value else { return }
                var changed = zone
                update(&changed, limited)
                save(changed)
            }), in: track)
            .controlSize(.small)
            .accessibilityLabel(title)
            .disabled(maximum <= track.lowerBound)
        }
    }
}

private struct DesignerZoneColorEditor: View {
    let zone: DesignerZone
    let index: Int
    let save: (DesignerZoneColor) -> Void
    @ObservedObject private var localization = LocalizationManager.shared
    @State private var invalidColor = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ColorPicker(localization.localizedString("designer.zoneColor", default: "Zone color"), selection: Binding(
                get: { designerZoneColor(zone, index: index) },
                set: { color in
                    guard let rgb = NSColor(color).usingColorSpace(.sRGB),
                          [rgb.redComponent, rgb.greenComponent, rgb.blueComponent].allSatisfy(\.isFinite) else {
                        invalidColor = true
                        return
                    }
                    func component(_ value: CGFloat) -> Int {
                        Int((min(1, max(0, value)) * 255).rounded())
                    }
                    invalidColor = false
                    save(DesignerZoneColor(red: component(rgb.redComponent), green: component(rgb.greenComponent),
                                           blue: component(rgb.blueComponent)))
                }
            ), supportsOpacity: false)
            if invalidColor {
                Text(localization.localizedString("designer.invalidZoneColor", default: "This color cannot be used. Choose another color."))
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
    }
}

struct DesignerSnapLayoutsView: View {
    let layouts: [DesignerLayout]
    let target: TargetWindowDetails?
    let snapEnabled: Bool
    let onZoneHover: (UUID, CGRect?) -> Void
    @ObservedObject private var localization = LocalizationManager.shared
    @Environment(\.colorScheme) private var colorScheme

    init(
        layouts: [DesignerLayout],
        target: TargetWindowDetails?,
        snapEnabled: Bool,
        onZoneHover: @escaping (UUID, CGRect?) -> Void = { _, _ in }
    ) {
        self.layouts = layouts
        self.target = target
        self.snapEnabled = snapEnabled
        self.onZoneHover = onZoneHover
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 10)], alignment: .leading, spacing: 10) {
            ForEach(layouts) { layout in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(layout.name).font(.system(size: 11, weight: .medium)).lineLimit(1)
                        Text("\(layout.resolution.width) × \(layout.resolution.height)")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 6)], spacing: 6) {
                        ForEach(Array(layout.zones.enumerated()), id: \.element.id) { index, zone in
                            zoneButton(zone, index: index, layout: layout)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }

    private func zoneButton(_ zone: DesignerZone, index: Int, layout: DesignerLayout) -> some View {
        let title = localization.localizedString("designer.zoneNumber", default: "Zone %@", index + 1)
        let previewRect = zone.previewFrame(
            in: CGRect(x: 0, y: 0, width: 1, height: 1),
            resolution: layout.resolution,
            gap: layout.effectiveGap(defaultGap: AppSettings.shared.windowGapPadding.rawValue)
        )
        return Button {
            WindowManager.shared.snapActiveWindow(to: zone, layout: layout, zoneNumber: index + 1)
        } label: {
            HStack(spacing: 5) {
                DesignerZoneThumbnail(zone: zone, index: index, isActive: target?.lastDesignerLayoutID == layout.id && target?.lastDesignerZoneID == zone.id)
                    .frame(width: 28, height: 18)
                Text(title).lineLimit(1)
            }
            .font(.system(size: 10, weight: .medium))
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(Color.slotnrSubtleSurface(colorScheme), in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .disabled(!snapEnabled)
        .help("\(layout.name) · \(title)")
        .onHover { hovering in
            onZoneHover(zone.id, hovering ? previewRect : nil)
        }
    }
}

struct DesignerZoneThumbnail: View {
    let zone: DesignerZone
    let index: Int
    let isActive: Bool

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Color.secondary.opacity(0.6), lineWidth: 1)
                Rectangle()
                    .fill(designerZoneColor(zone, index: index).opacity(isActive ? 0.9 : 0.6))
                    .frame(width: geometry.size.width * zone.width, height: geometry.size.height * zone.height)
                    .offset(x: geometry.size.width * zone.x, y: geometry.size.height * zone.y)
            }
        }
        .accessibilityHidden(true)
    }
}

private func designerZoneColor(_ zone: DesignerZone, index: Int) -> Color {
    let color = zone.color ?? DesignerZoneColor.defaultColor(at: index)
    return Color(.sRGB, red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255)
}

private func designerZoneDimensions(_ zone: DesignerZone, resolution: DesignerResolution, gap: Int,
                                    localization: LocalizationManager) -> String {
    let size = zone.targetSize(resolution: resolution, gap: gap)
    let dimensions = localization.localizedString("desktop.dimensionFormat", default: "%@ × %@",
                                                   Int(size.width.rounded()), Int(size.height.rounded()))
    return localization.localizedString("designer.gapValue", default: "%@ px", dimensions)
}

private struct DesignerZoneCanvas: View {
    let layout: DesignerLayout
    let resolution: DesignerResolution
    let gap: Int
    @Binding var selectedZoneID: UUID?
    let split: (UUID) -> Void
    let save: (DesignerZone) -> Void

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                SequoiaWallpaperView()
                ForEach(Array(layout.zones.enumerated()), id: \.element.id) { index, zone in
                    DesignerZoneEditor(zone: zone, index: index, size: geometry.size,
                                       resolution: resolution, gap: gap,
                                       selectedZoneID: $selectedZoneID, split: split, save: save)
                        .zIndex(selectedZoneID == zone.id ? 1 : 0)
                        .transition(.scale(scale: 0.85, anchor: UnitPoint(x: zone.x + zone.width / 2,
                                                                          y: zone.y + zone.height / 2))
                            .combined(with: .opacity))
                }
            }
            .coordinateSpace(name: "designer-zone-canvas")
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .aspectRatio(resolution.aspectRatio, contentMode: .fit)
    }
}

private struct DesignerZoneEditor: View {
    let zone: DesignerZone
    let index: Int
    let size: CGSize
    let resolution: DesignerResolution
    let gap: Int
    @Binding var selectedZoneID: UUID?
    let split: (UUID) -> Void
    let save: (DesignerZone) -> Void
    @ObservedObject private var localization = LocalizationManager.shared
    @State private var initial: DesignerZone?
    @State private var preview: DesignerZone?

    var body: some View {
        let current = preview ?? zone
        let zoneColor = designerZoneColor(current, index: index)
        let frame = current.previewFrame(in: CGRect(origin: .zero, size: size), resolution: resolution, gap: gap)
        let dimensions = designerZoneDimensions(current, resolution: resolution, gap: gap, localization: localization)
        let percentages = "\(Int((current.width * 100).rounded()))% × \(Int((current.height * 100).rounded()))%"
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color.white.opacity(0.94))
                .overlay(RoundedRectangle(cornerRadius: 5).fill(zoneColor.opacity(0.18)))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(selectedZoneID == zone.id ? Color.slotnrBlue : zoneColor.opacity(0.5), lineWidth: selectedZoneID == zone.id ? 2 : 1))
                .overlay {
                    if frame.width >= 60 && frame.height >= 58 {
                        VStack(spacing: 2) {
                            Text(localization.localizedString("designer.zoneNumber", default: "Zone %@", index + 1))
                                .font(.system(size: 11, weight: .semibold))
                                .lineLimit(1)
                            Text(percentages)
                                .font(.system(size: 9, weight: .medium, design: .monospaced))
                                .lineLimit(1)
                            Text(dimensions)
                                .font(.system(size: 9, weight: .medium, design: .monospaced))
                                .lineLimit(1)
                        }
                        .foregroundColor(.black.opacity(0.85))
                        .padding(4)
                        .allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
                .gesture(drag(resizing: false))
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.slotnrBlue)
                .padding(6)
                .contentShape(Rectangle())
                .gesture(drag(resizing: true))
        }
        .frame(width: frame.width, height: frame.height)
        .position(x: frame.midX, y: frame.midY)
        .simultaneousGesture(TapGesture().onEnded { selectedZoneID = zone.id })
        .simultaneousGesture(TapGesture(count: 2).onEnded {
            selectedZoneID = zone.id
            split(zone.id)
        })
        .accessibilityLabel(localization.localizedString("designer.zoneNumber", default: "Zone %@", index + 1))
        .accessibilityValue("\(percentages), \(dimensions)")
        .help("\(percentages) · \(dimensions)")
    }

    private func drag(resizing: Bool) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("designer-zone-canvas"))
            .onChanged { value in
                guard size.width > 0, size.height > 0 else { return }
                if initial == nil {
                    initial = zone
                    selectedZoneID = zone.id
                }
                guard let initial else { return }
                preview = initial.adjusted(translation: value.translation, canvasSize: size, resizing: resizing)
            }
            .onEnded { _ in
                if let preview { save(preview) }
                initial = nil
                preview = nil
            }
    }
}
