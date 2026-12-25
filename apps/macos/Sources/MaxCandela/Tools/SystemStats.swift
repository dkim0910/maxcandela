import Foundation
import IOKit
import IOKit.ps

/// Raw readings, split from the menu so the arithmetic is unit-testable —
/// and in a file of their own because the System widget reads them too:
/// this file is also compiled into the widget extension (project.yml), so
/// it must not use AppKit or anything else of the app's.
/// Everything here is a public Mach / IOKit / Foundation read that works
/// inside the sandbox — no SMC, no private frameworks, so no fan speeds and
/// no per-core temperatures (those need the privileged helper the App Store
/// forbids; see "Thermal handling" in CLAUDE.md).
enum SystemStats {
    struct CPUTicks: Equatable {
        var busy: UInt64
        var idle: UInt64
    }

    /// Cumulative CPU ticks since boot, all cores together.
    static func cpuTicks() -> CPUTicks? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        // cpu_ticks: (user, system, idle, nice)
        let ticks = info.cpu_ticks
        return CPUTicks(busy: UInt64(ticks.0) + UInt64(ticks.1) + UInt64(ticks.3), idle: UInt64(ticks.2))
    }

    /// Pure, unit-tested. Share of time spent busy between two samples, 0…1,
    /// or nil when no time passed (or the counters wrapped).
    static func cpuUsage(from previous: CPUTicks, to current: CPUTicks) -> Double? {
        guard current.busy >= previous.busy, current.idle >= previous.idle else { return nil }
        let busy = current.busy - previous.busy
        let total = busy + (current.idle - previous.idle)
        return total > 0 ? Double(busy) / Double(total) : nil
    }

    /// Memory in use the way Activity Monitor counts "Memory Used": app
    /// (active) + wired + compressed.
    static func memoryUsed() -> UInt64? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let pages = UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
        return pages * UInt64(vm_kernel_page_size)
    }

    /// Memory macOS has moved to the disk to make room: Activity Monitor's
    /// "Swap Used". 0 when there is none.
    static func swapUsed() -> UInt64? {
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.stride
        guard sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 else { return nil }
        return swap.xsu_used
    }

    static func disk() -> (free: Int64, total: Int64)? {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        guard let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey,
                                                               .volumeTotalCapacityKey]),
              let free = values.volumeAvailableCapacityForImportantUsage,
              let total = values.volumeTotalCapacity else { return nil }
        return (free, Int64(total))
    }

    struct Battery {
        var percent: Int
        var isCharging: Bool
        var cycleCount: Int?
        /// Full-charge capacity as a share of the design capacity, 0…1+.
        var health: Double?
    }

    /// nil on a Mac with no battery.
    static func battery() -> Battery? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any],
                  info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = info[kIOPSCurrentCapacityKey] as? Int,
                  let max = info[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            var battery = Battery(percent: Int((Double(current) / Double(max) * 100).rounded()),
                                  isCharging: info[kIOPSIsChargingKey] as? Bool ?? false)
            // Same registry entry ChassisTemperature reads, verified readable
            // under the shipping sandbox entitlements.
            let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
            if service != 0 {
                defer { IOObjectRelease(service) }
                func property(_ key: String) -> Any? {
                    IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
                }
                // macOS 27.3 has the two capacities only inside BatteryData
                // (seen 2026-12-23 on an M1 Pro); before, they were beside it.
                let details = property("BatteryData") as? [String: Any]
                func number(_ key: String) -> Double? {
                    ((property(key) ?? details?[key]) as? NSNumber)?.doubleValue
                }
                battery.cycleCount = number("CycleCount").map(Int.init)
                battery.health = health(rawMaxCapacity: number("AppleRawMaxCapacity"),
                                        designCapacity: number("DesignCapacity"))
            }
            return battery
        }
        return nil
    }

    /// Pure, unit-tested. Discards readings that can't be a real ratio.
    static func health(rawMaxCapacity: Double?, designCapacity: Double?) -> Double? {
        guard let rawMaxCapacity, let designCapacity, designCapacity > 0, rawMaxCapacity > 0 else { return nil }
        let ratio = rawMaxCapacity / designCapacity
        return (0.1...1.5).contains(ratio) ? ratio : nil
    }

    static func bootDate() -> Date? {
        var boot = timeval()
        var size = MemoryLayout<timeval>.stride
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0, boot.tv_sec > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(boot.tv_sec))
    }

    /// Pure, unit-tested. "3 d 4 h", "5 h 12 min", "8 min".
    static func uptimeText(seconds: TimeInterval) -> String {
        let minutes = max(0, Int(seconds / 60))
        let (d, h, m) = (minutes / 1440, (minutes % 1440) / 60, minutes % 60)
        if d > 0 { return "\(d) d \(h) h" }
        if h > 0 { return "\(h) h \(m) min" }
        return "\(m) min"
    }

    /// The Mac's address on the local network (first active IPv4 that isn't
    /// loopback or link-local). Read locally — nothing is sent anywhere.
    static func localIPAddress() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let interface = pointer.pointee
            guard let address = interface.ifa_addr, address.pointee.sa_family == UInt8(AF_INET),
                  interface.ifa_flags & UInt32(IFF_UP) != 0,
                  interface.ifa_flags & UInt32(IFF_LOOPBACK) == 0 else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count),
                              nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let text = String(cString: host)
            if !text.hasPrefix("169.254.") { return text }
        }
        return nil
    }
}
