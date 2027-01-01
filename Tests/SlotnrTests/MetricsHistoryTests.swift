import Foundation
import Testing
@testable import Slotnr

@Suite("Metrics history")
struct MetricsHistoryTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    @Test("metrics search matches app names and bundle IDs in any case")
    func search() {
        #expect(MetricsSearch.matches(name: "Visual Studio Code", bundleID: "com.example.editor", query: "  studio  "))
        #expect(MetricsSearch.matches(name: "Visual Studio Code", bundleID: "com.example.editor", query: "CODE example"))
        #expect(MetricsSearch.matches(name: "Café", bundleID: "example", query: "cafe"))
        #expect(MetricsSearch.matches(name: "Example", bundleID: "", query: "   "))
        #expect(!MetricsSearch.matches(name: "Visual Studio Code", bundleID: "com.example.editor", query: "studio missing"))
    }

    @Test("activity crossing midnight is attributed to each day")
    func crossesMidnight() {
        let start = Date(timeIntervalSince1970: 86_390)
        var history: [AppActivity] = []
        MetricsHistory.record(&history, bundleID: "example.app", name: "Example", from: start,
                              to: start.addingTimeInterval(30), calendar: calendar)
        #expect(history.count == 2)
        #expect(history[0].seconds == 10)
        #expect(history[1].seconds == 20)
    }

    @Test("retention includes today and drops earlier days")
    func retention() {
        var history: [AppActivity] = []
        let start = Date(timeIntervalSince1970: 0)
        for day in 0..<4 {
            let date = start.addingTimeInterval(Double(day) * 86_400)
            MetricsHistory.record(&history, bundleID: "example.app", name: "Example", from: date,
                                  to: date.addingTimeInterval(10), calendar: calendar)
        }
        MetricsHistory.prune(&history, days: 2, now: start.addingTimeInterval(3 * 86_400), calendar: calendar)
        #expect(history.map(\.day) == [start.addingTimeInterval(2 * 86_400), start.addingTimeInterval(3 * 86_400)])
    }

    @Test("empty identifiers and negative intervals do not create history")
    func invalidIntervals() {
        var history: [AppActivity] = []
        let now = Date()
        MetricsHistory.record(&history, bundleID: "", name: "Example", from: now, to: now.addingTimeInterval(1))
        MetricsHistory.record(&history, bundleID: "example.app", name: "Example", from: now, to: now.addingTimeInterval(-1))
        #expect(history.isEmpty)
    }

    @Test("activity stops at the idle threshold and ignores long sampling gaps")
    func idleThreshold() {
        #expect(MetricsHistory.activeSeconds(elapsed: 5, idle: 20) == 5)
        #expect(MetricsHistory.activeSeconds(elapsed: 5, idle: 302) == 3)
        #expect(MetricsHistory.activeSeconds(elapsed: 5, idle: 305) == 0)
        #expect(MetricsHistory.activeSeconds(elapsed: 11, idle: 0) == 0)
        #expect(MetricsHistory.activeSeconds(elapsed: 5, idle: .infinity) == 0)
    }

    @Test("metrics and activity tracking are opt-in and retention is configurable")
    func settings() {
        let suite = "test.slotnr.metrics.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let manager = MetricsManager(defaults: defaults)
        #expect(!manager.enabled)
        #expect(!manager.tracksActivity)
        #expect(manager.retentionDays == 30)
        manager.retentionDays = 7
        #expect(defaults.integer(forKey: "slotnr_metricsRetentionDays") == 7)
        manager.retentionDays = 500
        #expect(manager.retentionDays == 365)
        #expect(defaults.integer(forKey: "slotnr_metricsRetentionDays") == 365)
    }

    @Test("unreadable history is preserved until explicitly cleared")
    func corruptHistory() {
        let suite = "test.slotnr.metrics.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let corrupt = Data("invalid".utf8)
        defaults.set(corrupt, forKey: "slotnr_metricsActivityHistory")
        let manager = MetricsManager(defaults: defaults)
        #expect(manager.historyError != nil)
        manager.retentionDays = 7
        #expect(defaults.data(forKey: "slotnr_metricsActivityHistory") == corrupt)
        manager.clearHistory()
        #expect(manager.historyError == nil)
        #expect(defaults.data(forKey: "slotnr_metricsActivityHistory") == nil)
    }
}
