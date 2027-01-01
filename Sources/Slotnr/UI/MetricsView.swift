import SwiftUI
import AppKit

enum MetricsSearch {
    static func matches(name: String, bundleID: String, query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        return terms.allSatisfy { term in
            [name, bundleID].contains { $0.localizedStandardContains(String(term)) }
        }
    }
}

struct MetricsView: View {
    @ObservedObject var manager: MetricsManager
    @ObservedObject private var localization = LocalizationManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var search = ""
    let desktops: [DesktopInfo]
    let desktopsAvailable: Bool
    let availableWidth: CGFloat

    private var filteredApps: [AppMetric] {
        manager.apps.filter { MetricsSearch.matches(name: $0.name, bundleID: $0.bundleID, query: search) }
    }

    private var filteredHistory: [AppActivity] {
        manager.history
            .filter { MetricsSearch.matches(name: $0.name, bundleID: $0.bundleID, query: search) }
            .sorted { $0.day == $1.day ? $0.seconds > $1.seconds : $0.day > $1.day }
    }

    private func text(_ key: String, _ fallback: String) -> String {
        localization.localizedString(key, default: fallback)
    }

    private func duration(_ seconds: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.day, .hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        return formatter.string(from: max(0, seconds)) ?? "—"
    }

    private func value(_ metric: Double?) -> String {
        guard let metric else { return "—" }
        return String(format: "%.1f%%", metric)
    }

    private func appWindows(_ pid: pid_t) -> [DesktopWindow] {
        var seen = Set<CGWindowID>()
        return desktops.flatMap(\.windows).filter { $0.ownerPID == pid && seen.insert($0.id).inserted }
    }

    private func appDesktops(_ pid: pid_t) -> String {
        guard desktopsAvailable else { return "—" }
        let names = desktops.filter { $0.windows.contains { $0.ownerPID == pid } }.map(\.localizedDisplayName)
        return names.isEmpty ? "—" : names.joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(text("metrics.tab", "Metrics"))
                    .font(.system(size: 17, weight: .semibold))
                Text(text("metrics.explanation", "CPU and resident memory show the main app process only, not helper processes. CPU can exceed 100%."))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            searchField

            panel(title: text("metrics.runningApps", "Running apps")) {
                if manager.apps.isEmpty {
                    emptyMessage(text("metrics.noApps", "No running apps found."))
                } else if filteredApps.isEmpty {
                    emptyMessage(text("metrics.noMatches", "No apps match your search."))
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(filteredApps.enumerated()), id: \.element.id) { index, app in
                            if index > 0 { Divider() }
                            appRow(app)
                        }
                    }
                }
            }

            if manager.tracksActivity || !manager.history.isEmpty || manager.historyError != nil {
                panel(title: text("metrics.history", "Active time history")) {
                    Text(text("metrics.history.detail", "Foreground time while the Mac is in use, recorded only while Slotnr is running."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 8)

                    if let error = manager.historyError {
                        Text(localization.localizedString("metrics.history.error", default: "Activity history could not be read or saved: %@", error))
                            .font(.system(size: 11))
                            .foregroundColor(.red)
                    } else if manager.history.isEmpty {
                        emptyMessage(text("metrics.history.empty", "No activity recorded yet."))
                    } else if filteredHistory.isEmpty {
                        emptyMessage(text("metrics.noMatches", "No apps match your search."))
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(filteredHistory.enumerated()), id: \.element.id) { index, item in
                                if index > 0 { Divider() }
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.name).font(.system(size: 12, weight: .medium))
                                        Text(item.day, style: .date).font(.system(size: 10)).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text(duration(item.seconds))
                                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                                }
                                .padding(.vertical, 10)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { manager.startSampling() }
        .onDisappear { manager.stopSampling() }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField(text("metrics.search", "Search apps or bundle IDs…"), text: $search)
                .textFieldStyle(.plain)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(text("common.clear", "Clear"))
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(Color.slotnrSubtleSurface(colorScheme), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.slotnrBorder(colorScheme), lineWidth: 1))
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

    private func appRow(_ app: AppMetric) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if availableWidth >= 700 {
                HStack(alignment: .top, spacing: 16) {
                    appIdentity(app)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    metrics(app)
                }
            } else {
                appIdentity(app)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 12)], alignment: .leading, spacing: 8) {
                    metricValues(app)
                }
            }
            Text(appDesktops(app.id))
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private func appIdentity(_ app: AppMetric) -> some View {
        HStack(spacing: 8) {
            if let icon = app.icon {
                Image(nsImage: icon).resizable().frame(width: 28, height: 28)
            }
            Text(app.name).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
        }
    }

    private func metrics(_ app: AppMetric) -> some View {
        HStack(alignment: .top, spacing: 16) {
            metricValues(app)
        }
    }

    @ViewBuilder
    private func metricValues(_ app: AppMetric) -> some View {
        metricLabel(text("metrics.cpu", "CPU"), value(app.cpuPercent))
        metricLabel(text("metrics.memory", "Memory"), app.residentBytes.map { ByteCountFormatter.string(fromByteCount: Int64(clamping: $0), countStyle: .memory) } ?? "—")
        metricLabel(text("metrics.windows", "Windows"), desktopsAvailable ? "\(appWindows(app.id).count)" : "—")
        metricLabel(text("metrics.runningTime", "Time since launch"), app.launchDate.map { duration(Date().timeIntervalSince($0)) } ?? "—")
    }

    private func metricLabel(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 10)).foregroundColor(.secondary).lineLimit(1)
            Text(verbatim: value).font(.system(size: 12, weight: .medium).monospacedDigit()).lineLimit(1)
        }
        .frame(minWidth: 52, alignment: .leading)
    }
}
