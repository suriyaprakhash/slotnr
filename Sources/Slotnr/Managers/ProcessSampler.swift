import Darwin
import Foundation
import IOKit

/// Measures CPU, memory and GPU use per app, including its helper processes.
/// CPU and GPU are deltas, so the first sample of a process has no value.
final class ProcessSampler {
    private var previousCPU: [pid_t: (start: UInt64, time: UInt64)] = [:]
    private var previousGPU: [UInt64: UInt64] = [:]
    private var previousUptime: TimeInterval?

    private typealias ResponsiblePID = @convention(c) (pid_t) -> pid_t
    // Private, but it is the only way to attribute XPC helpers (e.g. Safari's web processes) to their app.
    private static let responsiblePID: ResponsiblePID? = dlsym(
        UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid"
    ).map { unsafeBitCast($0, to: ResponsiblePID.self) }

    func reset() {
        previousCPU.removeAll()
        previousGPU.removeAll()
        previousUptime = nil
    }

    /// `gpu` of the result is nil when this Mac does not report per-process GPU time.
    func sample(apps: Set<pid_t>) -> [pid_t: ResourceUsage] {
        let uptime = ProcessInfo.processInfo.systemUptime
        let elapsed = previousUptime.map { uptime - $0 } ?? 0
        previousUptime = uptime
        var timebase = mach_timebase_info()
        mach_timebase_info(&timebase)

        var usage: [pid_t: ResourceUsage] = [:]
        var owners: [pid_t: pid_t] = [:]
        var nextCPU: [pid_t: (start: UInt64, time: UInt64)] = [:]
        for pid in Self.allPIDs() {
            guard let owner = Self.owner(of: pid, apps: apps) else { continue }
            owners[pid] = owner
            var info = rusage_info_v4()
            let result = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            guard result == 0 else { continue }
            let time = info.ri_user_time &+ info.ri_system_time
            nextCPU[pid] = (info.ri_proc_start_abstime, time)
            var total = usage[owner] ?? ResourceUsage()
            total.memoryBytes = (total.memoryBytes ?? 0) + info.ri_phys_footprint
            if elapsed > 0, let previous = previousCPU[pid],
               previous.start == info.ri_proc_start_abstime, time >= previous.time {
                let percent = Self.cpuPercent(ticks: time - previous.time, numer: timebase.numer,
                                              denom: timebase.denom, elapsed: elapsed)
                total.cpuPercent = (total.cpuPercent ?? 0) + percent
            }
            usage[owner] = total
        }
        previousCPU = nextCPU

        if let clients = Self.gpuClients() {
            var nextGPU: [UInt64: UInt64] = [:]
            var percents: [pid_t: Double] = [:]
            for client in clients {
                nextGPU[client.id] = client.nanoseconds
                guard elapsed > 0, let owner = owners[client.pid], let previous = previousGPU[client.id],
                      client.nanoseconds >= previous else { continue }
                percents[owner, default: 0] += Double(client.nanoseconds - previous) / 1_000_000_000 / elapsed * 100
            }
            previousGPU = nextGPU
            if elapsed > 0 {
                for pid in usage.keys { usage[pid]?.gpuPercent = percents[pid] ?? 0 }
            }
        }
        return usage
    }

    /// Process times are in Mach ticks, which are not nanoseconds on Apple silicon.
    static func cpuPercent(ticks: UInt64, numer: UInt32, denom: UInt32, elapsed: TimeInterval) -> Double {
        guard denom > 0, elapsed > 0 else { return 0 }
        return Double(ticks) * Double(numer) / Double(denom) / 1_000_000_000 / elapsed * 100
    }

    private static func allPIDs() -> [pid_t] {
        var pids = [pid_t](repeating: 0, count: Int(max(0, proc_listallpids(nil, 0))) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        return Array(pids.prefix(Int(max(0, count)))).filter { $0 > 0 }
    }

    private static func owner(of pid: pid_t, apps: Set<pid_t>) -> pid_t? {
        if apps.contains(pid) { return pid }
        if let responsible = responsiblePID?(pid), apps.contains(responsible) { return responsible }
        var current = pid
        for _ in 0..<16 {
            var info = proc_bsdinfo()
            let size = Int32(MemoryLayout<proc_bsdinfo>.size)
            guard proc_pidinfo(current, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
            current = pid_t(info.pbi_ppid)
            if current <= 1 { return nil }
            if apps.contains(current) { return current }
        }
        return nil
    }

    /// Accumulated GPU time of every accelerator client, from undocumented IORegistry properties.
    private static func gpuClients() -> [(id: UInt64, pid: pid_t, nanoseconds: UInt64)]? {
        var accelerators: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"),
                                           &accelerators) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(accelerators) }
        var clients: [(id: UInt64, pid: pid_t, nanoseconds: UInt64)] = []
        var supported = false
        while case let accelerator = IOIteratorNext(accelerators), accelerator != 0 {
            defer { IOObjectRelease(accelerator) }
            var children: io_iterator_t = 0
            guard IORegistryEntryGetChildIterator(accelerator, kIOServicePlane, &children) == KERN_SUCCESS else { continue }
            defer { IOObjectRelease(children) }
            while case let child = IOIteratorNext(children), child != 0 {
                defer { IOObjectRelease(child) }
                func property(_ key: String) -> Any? {
                    IORegistryEntryCreateCFProperty(child, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
                }
                // Formatted as "pid 123, Name".
                guard let creator = property("IOUserClientCreator") as? String,
                      let pid = creator.split(separator: ",").first?.split(separator: " ").last.flatMap({ pid_t($0) }),
                      let entries = property("AppUsage") as? [[String: Any]] else { continue }
                supported = true
                var id: UInt64 = 0
                guard IORegistryEntryGetRegistryEntryID(child, &id) == KERN_SUCCESS else { continue }
                let total = entries.reduce(UInt64(0)) {
                    $0 &+ (($1["accumulatedGPUTime"] as? NSNumber)?.uint64Value ?? 0)
                }
                clients.append((id, pid, total))
            }
        }
        return supported ? clients : nil
    }
}
