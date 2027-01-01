import Foundation

struct AppActivity: Codable, Equatable, Identifiable {
    var id: String { "\(day.timeIntervalSince1970):\(bundleID)" }
    let day: Date
    let bundleID: String
    var name: String
    var seconds: TimeInterval
}

enum MetricsHistory {
    static func activeSeconds(elapsed: TimeInterval, idle: TimeInterval) -> TimeInterval {
        guard elapsed > 0, elapsed <= 10, idle.isFinite, idle >= 0 else { return 0 }
        return min(elapsed, max(0, 300 - max(0, idle - elapsed)))
    }

    static func record(
        _ history: inout [AppActivity], bundleID: String, name: String,
        from start: Date, to end: Date, calendar: Calendar = .current
    ) {
        guard !bundleID.isEmpty, end > start else { return }
        var cursor = start
        while cursor < end {
            let day = calendar.startOfDay(for: cursor)
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day), nextDay > cursor else { return }
            let segmentEnd = min(end, nextDay)
            if let index = history.firstIndex(where: { $0.day == day && $0.bundleID == bundleID }) {
                history[index].name = name
                history[index].seconds += segmentEnd.timeIntervalSince(cursor)
            } else {
                history.append(AppActivity(day: day, bundleID: bundleID, name: name,
                                           seconds: segmentEnd.timeIntervalSince(cursor)))
            }
            cursor = segmentEnd
        }
    }

    static func prune(_ history: inout [AppActivity], days: Int, now: Date, calendar: Calendar = .current) {
        guard let earliest = calendar.date(byAdding: .day, value: -(max(1, days) - 1),
                                           to: calendar.startOfDay(for: now)) else { return }
        history.removeAll { $0.day < earliest }
    }
}
