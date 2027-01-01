import Foundation
import CoreGraphics

struct ResourceUsage: Equatable {
    var cpuPercent: Double?
    var memoryBytes: UInt64?
    var gpuPercent: Double?
}

/// Time-weighted resource totals. Each resource keeps its own measured time
/// because a value can be unavailable for some samples.
struct ResourceTotals: Codable, Equatable {
    var seconds: TimeInterval = 0
    var cpu = 0.0
    var cpuSeconds: TimeInterval = 0
    var memory = 0.0
    var memorySeconds: TimeInterval = 0
    var gpu = 0.0
    var gpuSeconds: TimeInterval = 0

    var averageCPU: Double? { cpuSeconds > 0 ? cpu / cpuSeconds : nil }
    var averageMemory: Double? { memorySeconds > 0 ? memory / memorySeconds : nil }
    var averageGPU: Double? { gpuSeconds > 0 ? gpu / gpuSeconds : nil }

    mutating func add(_ usage: ResourceUsage, duration: TimeInterval) {
        seconds += duration
        if let value = usage.cpuPercent {
            cpu += value * duration
            cpuSeconds += duration
        }
        if let value = usage.memoryBytes {
            memory += Double(value) * duration
            memorySeconds += duration
        }
        if let value = usage.gpuPercent {
            gpu += value * duration
            gpuSeconds += duration
        }
    }

    mutating func add(_ other: ResourceTotals) {
        seconds += other.seconds
        cpu += other.cpu
        cpuSeconds += other.cpuSeconds
        memory += other.memory
        memorySeconds += other.memorySeconds
        gpu += other.gpu
        gpuSeconds += other.gpuSeconds
    }
}

struct SlotPlacement: Equatable {
    let inSlot: Bool
    /// Fraction of the display's usable area covered by the window.
    let coverage: Double

    /// Edges may differ by a few points because some apps resize in steps.
    static func matches(_ frame: CGRect, _ target: CGRect, tolerance: CGFloat = 12) -> Bool {
        abs(frame.minX - target.minX) <= tolerance && abs(frame.minY - target.minY) <= tolerance
            && abs(frame.maxX - target.maxX) <= tolerance && abs(frame.maxY - target.maxY) <= tolerance
    }

    static func coverage(of frame: CGRect, in bounds: CGRect) -> Double {
        let visible = frame.intersection(bounds)
        guard !visible.isNull, bounds.width > 0, bounds.height > 0 else { return 0 }
        return Double(visible.width * visible.height / (bounds.width * bounds.height))
    }
}

struct SlotStats: Codable, Equatable {
    var inSlot = ResourceTotals()
    var outOfSlot = ResourceTotals()
    /// Screen coverage fraction multiplied by seconds.
    var coverage = 0.0

    var seconds: TimeInterval { inSlot.seconds + outOfSlot.seconds }
    var timeInSlot: Double? { seconds > 0 ? inSlot.seconds / seconds : nil }
    var averageCoverage: Double? { seconds > 0 ? coverage / seconds : nil }

    mutating func add(_ placement: SlotPlacement, usage: ResourceUsage, duration: TimeInterval) {
        if placement.inSlot {
            inSlot.add(usage, duration: duration)
        } else {
            outOfSlot.add(usage, duration: duration)
        }
        coverage += placement.coverage * duration
    }

    mutating func add(_ other: SlotStats) {
        inSlot.add(other.inSlot)
        outOfSlot.add(other.outOfSlot)
        coverage += other.coverage
    }
}

struct AppActivity: Codable, Equatable, Identifiable {
    var id: String { "\(day.timeIntervalSince1970):\(bundleID)" }
    let day: Date
    let bundleID: String
    var name: String
    var seconds: TimeInterval
    /// Nil for time recorded while the window position could not be read.
    var slot: SlotStats? = nil
}

enum MetricsHistory {
    static func activeSeconds(elapsed: TimeInterval, idle: TimeInterval) -> TimeInterval {
        guard elapsed > 0, elapsed <= 10, idle.isFinite, idle >= 0 else { return 0 }
        return min(elapsed, max(0, 300 - max(0, idle - elapsed)))
    }

    static func record(
        _ history: inout [AppActivity], bundleID: String, name: String,
        from start: Date, to end: Date, placement: SlotPlacement? = nil,
        usage: ResourceUsage = ResourceUsage(), calendar: Calendar = .current
    ) {
        guard !bundleID.isEmpty, end > start else { return }
        var cursor = start
        while cursor < end {
            let day = calendar.startOfDay(for: cursor)
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day), nextDay > cursor else { return }
            let segmentEnd = min(end, nextDay)
            let duration = segmentEnd.timeIntervalSince(cursor)
            let index: Int
            if let existing = history.firstIndex(where: { $0.day == day && $0.bundleID == bundleID }) {
                index = existing
                history[index].name = name
                history[index].seconds += duration
            } else {
                index = history.count
                history.append(AppActivity(day: day, bundleID: bundleID, name: name, seconds: duration))
            }
            if let placement {
                var stats = history[index].slot ?? SlotStats()
                stats.add(placement, usage: usage, duration: duration)
                history[index].slot = stats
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
