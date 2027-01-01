import AppKit
import Combine
import CoreGraphics
import Darwin

struct AppMetric: Identifiable {
    let id: pid_t
    let name: String
    let bundleID: String
    let launchDate: Date?
    let cpuPercent: Double?
    let residentBytes: UInt64?
    let icon: NSImage?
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
    @Published private(set) var history: [AppActivity] = []
    @Published private(set) var historyError: String?

    private let defaults: UserDefaults
    private let historyKey = "slotnr_metricsActivityHistory"
    private var previousCPU: [pid_t: (launch: Date?, time: UInt64, uptime: TimeInterval)] = [:]
    private var samplingTimer: Timer?
    private var trackingTimer: Timer?
    private var lastTrackingDate: Date?
    private var lastTrackingUptime: TimeInterval?
    private var trackedApp: (id: String, name: String)?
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
        sample()
        samplingTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self else { return }
            guard AppDelegate.shared?.mainWindow?.isVisible == true else {
                self.previousCPU.removeAll()
                return
            }
            self.sample()
        }
    }

    func stopSampling() {
        samplingTimer?.invalidate()
        samplingTimer = nil
        previousCPU.removeAll()
    }

    private func sample() {
        let uptime = ProcessInfo.processInfo.systemUptime
        var next: [pid_t: (launch: Date?, time: UInt64, uptime: TimeInterval)] = [:]
        apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !$0.isTerminated }
            .map { app in
                var info = proc_taskinfo()
                let size = Int32(MemoryLayout<proc_taskinfo>.size)
                let success = proc_pidinfo(app.processIdentifier, PROC_PIDTASKINFO, 0, &info, size) == size
                let total = info.pti_total_user &+ info.pti_total_system
                var cpu: Double?
                if success {
                    if let previous = previousCPU[app.processIdentifier],
                       previous.launch == app.launchDate, total >= previous.time, uptime > previous.uptime {
                        cpu = Double(total - previous.time) / 1_000_000_000 / (uptime - previous.uptime) * 100
                    }
                    next[app.processIdentifier] = (app.launchDate, total, uptime)
                }
                return AppMetric(id: app.processIdentifier, name: app.localizedName ?? app.bundleIdentifier ?? "\(app.processIdentifier)",
                                 bundleID: app.bundleIdentifier ?? "", launchDate: app.launchDate, cpuPercent: cpu,
                                 residentBytes: success ? info.pti_resident_size : nil, icon: app.icon)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        previousCPU = next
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
        trackedApp = (id, app.localizedName ?? id)
    }

    private func resetTrackingClock() {
        lastTrackingDate = Date()
        lastTrackingUptime = ProcessInfo.processInfo.systemUptime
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
        MetricsHistory.record(&history, bundleID: app.id, name: app.name,
                              from: start, to: start.addingTimeInterval(activeSeconds))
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
