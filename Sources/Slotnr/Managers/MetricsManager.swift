import AppKit
import Combine
import CoreGraphics
import Darwin

struct AppMetric: Identifiable {
    let id: pid_t
    let name: String
    let bundleID: String
    let launchDate: Date?
    let usage: ResourceUsage
    let icon: NSImage?
}

struct MetricPoint: Equatable {
    let date: Date
    let usage: ResourceUsage
}

/// One entry of the Metrics sidebar: a running app, or one that only has history.
struct MetricsItem: Identifiable {
    let id: String
    let name: String
    let bundleID: String
    let icon: NSImage?
    let app: AppMetric?
}

final class MetricsManager: ObservableObject {
    static let shared = MetricsManager()

    @Published var enabled: Bool {
        didSet {
            defaults.set(enabled, forKey: "slotnr_metricsEnabled")
            configureTracking()
        }
    }
    @Published var tracksActivity: Bool {
        didSet {
            defaults.set(tracksActivity, forKey: "slotnr_metricsTrackActivity")
            configureTracking()
        }
    }
    @Published var retentionDays: Int {
        didSet {
            let clamped = min(365, max(1, retentionDays))
            if clamped != retentionDays {
                retentionDays = clamped
            }
            defaults.set(clamped, forKey: "slotnr_metricsRetentionDays")
            pruneAndSave()
        }
    }
    @Published private(set) var apps: [AppMetric] = []
    /// Live samples per process, kept only while the Metrics tab is visible.
    @Published private(set) var series: [pid_t: [MetricPoint]] = [:]
    @Published var selectedID: String? {
        didSet { if selectedID != oldValue { updatePlacement() } }
    }
    @Published private(set) var selectedPlacement: SlotPlacement?
    @Published private(set) var history: [AppActivity] = []
    @Published private(set) var historyError: String?

    private let defaults: UserDefaults
    private let historyKey = "slotnr_metricsActivityHistory"
    static let seriesLimit = 150
    static let samplingInterval: TimeInterval = 2
    private let liveSampler = ProcessSampler()
    private let trackingSampler = ProcessSampler()
    private var samplingTimer: Timer?
    private var trackingTimer: Timer?
    private var lastTrackingDate: Date?
    private var lastTrackingUptime: TimeInterval?
    private var trackedApp: (id: String, name: String, app: NSRunningApplication)?
    private var sessionActive = true
    private var awake = true
    private var screenAwake = true
    private var screenLocked = false
    private var observers: [NSObjectProtocol] = []
    private var canWriteHistory = true

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = defaults.bool(forKey: "slotnr_metricsEnabled")
        tracksActivity = defaults.bool(forKey: "slotnr_metricsTrackActivity")
        let storedDays = defaults.object(forKey: "slotnr_metricsRetentionDays") as? Int ?? 30
        retentionDays = min(365, max(1, storedDays))
        if let data = defaults.data(forKey: historyKey) {
            do {
                history = try JSONDecoder().decode([AppActivity].self, from: data)
            } catch {
                historyError = error.localizedDescription
                canWriteHistory = false
            }
        }
        installObservers()
        pruneAndSave()
        configureTracking()
    }

    deinit {
        samplingTimer?.invalidate()
        trackingTimer?.invalidate()
        for observer in observers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            DistributedNotificationCenter.default().removeObserver(observer)
        }
    }

    func startSampling() {
        guard enabled, samplingTimer == nil else { return }
        samplingTimer = Timer.scheduledTimer(withTimeInterval: Self.samplingInterval, repeats: true) { [weak self] _ in
            guard let self else { return }
            guard AppDelegate.shared?.mainWindow?.isVisible == true else {
                self.resetLiveSamples()
                return
            }
            self.sample()
        }
        sample()
    }

    func stopSampling() {
        samplingTimer?.invalidate()
        samplingTimer = nil
        resetLiveSamples()
    }

    private func resetLiveSamples() {
        liveSampler.reset()
        series = [:]
    }

    private static func regularApps() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !$0.isTerminated }
    }

    private func sample() {
        let running = Self.regularApps()
        let usage = liveSampler.sample(apps: Set(running.map(\.processIdentifier)))
        apps = running
            .map { app in
                AppMetric(id: app.processIdentifier, name: app.localizedName ?? app.bundleIdentifier ?? "\(app.processIdentifier)",
                          bundleID: app.bundleIdentifier ?? "", launchDate: app.launchDate,
                          usage: usage[app.processIdentifier] ?? ResourceUsage(), icon: app.icon)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let now = Date()
        var next: [pid_t: [MetricPoint]] = [:]
        for app in apps {
            let points = (series[app.id] ?? []) + [MetricPoint(date: now, usage: app.usage)]
            next[app.id] = Array(points.suffix(Self.seriesLimit))
        }
        series = next
        updatePlacement()
    }

    var items: [MetricsItem] {
        let running = apps.map {
            MetricsItem(id: "pid:\($0.id)", name: $0.name, bundleID: $0.bundleID, icon: $0.icon, app: $0)
        }
        var seen = Set(apps.map(\.bundleID))
        let stopped = history.sorted { $0.day > $1.day }
            .filter { seen.insert($0.bundleID).inserted }
            .map { MetricsItem(id: $0.bundleID, name: $0.name, bundleID: $0.bundleID, icon: nil, app: nil) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return running + stopped
    }

    var selectedItem: MetricsItem? {
        let items = items
        return items.first { $0.id == selectedID } ?? items.first
    }

    private func updatePlacement() {
        guard samplingTimer != nil, let pid = selectedItem?.app?.id,
              let app = NSRunningApplication(processIdentifier: pid) else {
            selectedPlacement = nil
            return
        }
        selectedPlacement = WindowManager.shared.slotPlacement(for: app)
    }

    private func installObservers() {
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            self?.recordActivity()
            self?.updateTrackedApp()
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.recordActivity()
            self?.sessionActive = false
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.sessionActive = true
            self?.resetTrackingClock()
            self?.updateTrackedApp()
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.recordActivity()
            self?.awake = false
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.awake = true
            self?.resetTrackingClock()
            self?.updateTrackedApp()
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.recordActivity()
            self?.screenAwake = false
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.screenAwake = true
            self?.resetTrackingClock()
            self?.updateTrackedApp()
        })
        let distributed = DistributedNotificationCenter.default()
        observers.append(distributed.addObserver(forName: NSNotification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            self?.recordActivity()
            self?.screenLocked = true
        })
        observers.append(distributed.addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            self?.screenLocked = false
            self?.resetTrackingClock()
            self?.updateTrackedApp()
        })
    }

    private func configureTracking() {
        trackingTimer?.invalidate()
        trackingTimer = nil
        lastTrackingDate = nil
        lastTrackingUptime = nil
        trackedApp = nil
        if !enabled { stopSampling(); apps = [] }
        guard enabled && tracksActivity && canWriteHistory else { return }
        pruneAndSave()
        updateTrackedApp()
        resetTrackingClock()
        trackingTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.recordActivity()
        }
    }

    private func updateTrackedApp() {
        guard enabled, tracksActivity, canWriteHistory,
              let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier,
              app.activationPolicy == .regular, !id.isEmpty else {
            trackedApp = nil
            return
        }
        trackedApp = (id, app.localizedName ?? id, app)
    }

    private func resetTrackingClock() {
        lastTrackingDate = Date()
        lastTrackingUptime = ProcessInfo.processInfo.systemUptime
        trackingSampler.reset()
        _ = trackingSampler.sample(apps: Set(Self.regularApps().map(\.processIdentifier)))
    }

    private func recordActivity() {
        guard enabled, tracksActivity, canWriteHistory else { return }
        let now = Date()
        let uptime = ProcessInfo.processInfo.systemUptime
        defer { lastTrackingDate = now; lastTrackingUptime = uptime }
        guard let start = lastTrackingDate, let previousUptime = lastTrackingUptime,
              let app = trackedApp, sessionActive, awake, screenAwake, !screenLocked else { return }
        let elapsed = uptime - previousUptime
        guard elapsed > 0, elapsed <= 10, abs(now.timeIntervalSince(start) - elapsed) < 2 else { return }
        let idle = CGEventSource.secondsSinceLastEventType(
            .combinedSessionState, eventType: CGEventType(rawValue: UInt32.max)!
        )
        let activeSeconds = MetricsHistory.activeSeconds(elapsed: elapsed, idle: idle)
        guard activeSeconds > 0 else { return }
        let usage = trackingSampler.sample(apps: Set(Self.regularApps().map(\.processIdentifier)))
        MetricsHistory.record(&history, bundleID: app.id, name: app.name,
                              from: start, to: start.addingTimeInterval(activeSeconds),
                              placement: WindowManager.shared.slotPlacement(for: app.app),
                              usage: usage[app.app.processIdentifier] ?? ResourceUsage())
        pruneAndSave()
    }

    private func pruneAndSave() {
        guard canWriteHistory else { return }
        MetricsHistory.prune(&history, days: retentionDays, now: Date())
        do {
            defaults.set(try JSONEncoder().encode(history), forKey: historyKey)
            historyError = nil
        } catch {
            historyError = error.localizedDescription
        }
    }

    func clearHistory() {
        defaults.removeObject(forKey: historyKey)
        history = []
        historyError = nil
        canWriteHistory = true
        configureTracking()
    }
}
