import SwiftUI
import AppKit
import Charts

enum MetricsSearch {
    static func matches(name: String, bundleID: String, query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        return terms.allSatisfy { term in
            [name, bundleID].contains { $0.localizedStandardContains(String(term)) }
        }
    }
}

enum MetricsFormat {
    static func percent(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.1f%%", value)
    }

    static func memory(_ bytes: Double?) -> String {
        guard let bytes else { return "—" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        formatter.allowsNonnumericFormatting = false
        return formatter.string(fromByteCount: Int64(max(0, bytes)))
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.day, .hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        return formatter.string(from: max(0, seconds)) ?? "—"
    }
}

/// Details of the app selected in the Metrics sidebar.
struct MetricsView: View {
    @ObservedObject var manager: MetricsManager
    @ObservedObject private var localization = LocalizationManager.shared
    @Environment(\.colorScheme) private var colorScheme
    let desktops: [DesktopInfo]
    let desktopsAvailable: Bool
    let accessibilityEnabled: Bool
    let availableWidth: CGFloat

    private func text(_ key: String, _ fallback: String) -> String {
        localization.localizedString(key, default: fallback)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let item = manager.selectedItem {
                header(item)
                if let app = item.app {
                    livePanel(app)
                }
                slotPanel(item)
                historyPanel(item)
            } else {
                emptyMessage(text("metrics.noApps", "No running apps found."))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { manager.startSampling() }
        .onDisappear { manager.stopSampling() }
    }

    private func header(_ item: MetricsItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if let icon = item.icon {
                    Image(nsImage: icon).resizable().frame(width: 36, height: 36)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(.system(size: 17, weight: .semibold))
                    Text(verbatim: item.bundleID).font(.system(size: 11)).foregroundColor(.secondary)
                }
            }
            if let app = item.app {
                statGrid {
                    stat(text("metrics.cpu", "CPU"), MetricsFormat.percent(app.usage.cpuPercent))
                    stat(text("metrics.memory", "Memory"), MetricsFormat.memory(app.usage.memoryBytes.map { Double($0) }))
                    stat(text("metrics.gpu", "GPU"), MetricsFormat.percent(app.usage.gpuPercent))
                    stat(text("metrics.windows", "Windows"), desktopsAvailable ? "\(windowCount(app.id))" : "—")
                    stat(text("metrics.runningTime", "Time since launch"),
                         app.launchDate.map { MetricsFormat.duration(Date().timeIntervalSince($0)) } ?? "—")
                    stat(text("metrics.desktops", "Desktops"), appDesktops(app.id))
                }
            } else {
                Text(text("metrics.notRunning", "Not running"))
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
        }
    }

    private func windowCount(_ pid: pid_t) -> Int {
        Set(desktops.flatMap(\.windows).filter { $0.ownerPID == pid }.map(\.id)).count
    }

    private func appDesktops(_ pid: pid_t) -> String {
        guard desktopsAvailable else { return "—" }
        let names = desktops.filter { $0.windows.contains { $0.ownerPID == pid } }.map(\.localizedDisplayName)
        return names.isEmpty ? "—" : names.joined(separator: ", ")
    }

    private func livePanel(_ app: AppMetric) -> some View {
        let points = manager.series[app.id] ?? []
        return panel(title: text("metrics.live", "Live usage")) {
            detail(text("metrics.explanation", "Last 5 minutes while this tab is visible. Includes helper processes where macOS allows it. CPU can exceed 100%."))
            chart(text("metrics.cpu", "CPU"), points: points, format: { MetricsFormat.percent($0) }) { $0.cpuPercent }
            chart(text("metrics.memory", "Memory"), points: points, format: { MetricsFormat.memory($0) }) {
                $0.memoryBytes.map { Double($0) }
            }
            if points.count > 1 && points.allSatisfy({ $0.usage.gpuPercent == nil }) {
                detail(text("metrics.gpuUnavailable", "GPU use is not available on this Mac."))
            } else {
                chart(text("metrics.gpu", "GPU"), points: points, format: { MetricsFormat.percent($0) }) { $0.gpuPercent }
            }
        }
    }

    @ViewBuilder
    private func chart(_ title: String, points: [MetricPoint], format: @escaping (Double) -> String,
                       value: (ResourceUsage) -> Double?) -> some View {
        let samples = points.compactMap { point in
            value(point.usage).map { (date: point.date, value: $0) }
        }
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 11, weight: .medium))
                Spacer()
                Text(verbatim: samples.last.map { format($0.value) } ?? "—")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
            }
            if samples.count < 2 {
                detail(text("metrics.collecting", "Collecting samples…"))
                    .frame(height: 90, alignment: .center)
            } else {
                let end = samples[samples.count - 1].date
                let start = end.addingTimeInterval(-Double(MetricsManager.seriesLimit) * MetricsManager.samplingInterval)
                let peak = samples.map(\.value).max() ?? 0
                Chart(samples, id: \.date) { sample in
                    AreaMark(x: .value(title, sample.date), y: .value(title, sample.value))
                        .foregroundStyle(Color.slotnrBlue.opacity(0.18))
                    LineMark(x: .value(title, sample.date), y: .value(title, sample.value))
                        .foregroundStyle(Color.slotnrBlue)
                }
                .chartXScale(domain: start...end)
                .chartYScale(domain: 0...max(peak * 1.15, 1))
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(values: .automatic(desiredCount: 3)) { mark in
                        AxisGridLine()
                        AxisValueLabel {
                            if let number = mark.as(Double.self) {
                                Text(verbatim: format(number))
                            }
                        }
                    }
                }
                .frame(height: 90)
                .accessibilityLabel(title)
                .accessibilityValue(format(samples[samples.count - 1].value))
            }
        }
    }

    private func slotPanel(_ item: MetricsItem) -> some View {
        let records = manager.history.filter { $0.bundleID == item.bundleID }
        let stats = records.compactMap(\.slot).reduce(into: SlotStats()) { $0.add($1) }
        return panel(title: text("metrics.slot", "Slot usage")) {
            detail(text("metrics.slot.detail", "A window is in a slot when it matches a snap zone, a Designer zone or a saved slot. Differences between in and out of slot do not show that the slot caused them."))

            if item.app != nil {
                if !accessibilityEnabled {
                    detail(text("metrics.slot.needsAccessibility", "Grant Accessibility access to measure window placement."))
                } else if let placement = manager.selectedPlacement {
                    statGrid {
                        stat(text("metrics.slot.now", "Window now"), placement.inSlot
                             ? text("metrics.slot.inSlot", "In a slot") : text("metrics.slot.outOfSlot", "Out of slot"))
                        stat(text("metrics.slot.coverage", "Screen coverage"), MetricsFormat.percent(placement.coverage * 100))
                    }
                }
            }

            if !manager.tracksActivity {
                detail(localization.localizedString("metrics.slot.enableTracking", default: "Turn on “%1$@” under %2$@ to record time in slot.",
                                                    text("metrics.track", "Track active app time"),
                                                    text("sidebar.privacy", "Privacy & Analytics")))
            }

            if stats.seconds > 0 {
                Divider()
                statGrid {
                    stat(text("metrics.slot.activeTime", "Active time"), MetricsFormat.duration(stats.seconds))
                    stat(text("metrics.slot.timeInSlot", "Time in slot"), MetricsFormat.percent(stats.timeInSlot.map { $0 * 100 }))
                    stat(text("metrics.slot.averageCoverage", "Average screen coverage"),
                         MetricsFormat.percent(stats.averageCoverage.map { $0 * 100 }))
                }
                comparison(stats)
            } else if manager.tracksActivity {
                emptyMessage(text("metrics.slot.empty", "No slot data recorded yet."))
            }
        }
    }

    private func comparison(_ stats: SlotStats) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 6) {
            GridRow {
                Text(verbatim: "")
                Text(text("metrics.slot.inSlot", "In a slot"))
                Text(text("metrics.slot.outOfSlot", "Out of slot"))
            }
            .foregroundColor(.secondary)
            comparisonRow(text("metrics.cpu", "CPU"), MetricsFormat.percent(stats.inSlot.averageCPU),
                          MetricsFormat.percent(stats.outOfSlot.averageCPU))
            comparisonRow(text("metrics.memory", "Memory"), MetricsFormat.memory(stats.inSlot.averageMemory),
                          MetricsFormat.memory(stats.outOfSlot.averageMemory))
            comparisonRow(text("metrics.gpu", "GPU"), MetricsFormat.percent(stats.inSlot.averageGPU),
                          MetricsFormat.percent(stats.outOfSlot.averageGPU))
        }
        .font(.system(size: 12).monospacedDigit())
    }

    private func comparisonRow(_ label: String, _ inSlot: String, _ outOfSlot: String) -> some View {
        GridRow {
            Text(label)
            Text(verbatim: inSlot)
            Text(verbatim: outOfSlot)
        }
    }

    @ViewBuilder
    private func historyPanel(_ item: MetricsItem) -> some View {
        let records = manager.history.filter { $0.bundleID == item.bundleID }.sorted { $0.day > $1.day }
        if manager.tracksActivity || !manager.history.isEmpty || manager.historyError != nil {
            panel(title: text("metrics.history", "Active time history")) {
                detail(text("metrics.history.detail", "Foreground time while the Mac is in use, recorded only while Slotnr is running."))

                if let error = manager.historyError {
                    Text(localization.localizedString("metrics.history.error", default: "Activity history could not be read or saved: %@", error))
                        .font(.system(size: 11))
                        .foregroundColor(.red)
                } else if records.isEmpty {
                    emptyMessage(text("metrics.history.empty", "No activity recorded yet."))
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                            if index > 0 { Divider() }
                            HStack(spacing: 12) {
                                Text(record.day, style: .date).font(.system(size: 12, weight: .medium))
                                Spacer()
                                if let share = record.slot?.timeInSlot {
                                    Text(localization.localizedString("metrics.slot.percentInSlot", default: "%@ in slot",
                                                                      MetricsFormat.percent(share * 100)))
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                                Text(MetricsFormat.duration(record.seconds))
                                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                            }
                            .padding(.vertical, 10)
                        }
                    }
                }
            }
        }
    }

    private func statGrid<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: availableWidth < 500 ? 100 : 140), spacing: 12, alignment: .topLeading)],
                  alignment: .leading, spacing: 10, content: content)
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 10)).foregroundColor(.secondary)
            Text(verbatim: value).font(.system(size: 12, weight: .medium).monospacedDigit()).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func detail(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func panel<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 13, weight: .semibold))
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.slotnrCardBg(colorScheme), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.slotnrBorder(colorScheme), lineWidth: 1))
    }

    private func emptyMessage(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 12))
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
    }
}
