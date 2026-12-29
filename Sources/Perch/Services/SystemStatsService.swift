import Combine
import Darwin
import Foundation

struct SystemStats: Equatable, Sendable {
    var memoryUsedBytes: UInt64
    var memoryTotalBytes: UInt64
    var cpuPercent: Double
    var diskFreeBytes: Int64
    var diskTotalBytes: Int64

    var memoryUsedGB: Double { Double(memoryUsedBytes) / 1_073_741_824 }
    var memoryTotalGB: Double { Double(memoryTotalBytes) / 1_073_741_824 }
    var memoryFraction: Double {
        guard memoryTotalBytes > 0 else { return 0 }
        return min(1, Double(memoryUsedBytes) / Double(memoryTotalBytes))
    }

    var diskFreeGB: Double { Double(diskFreeBytes) / 1_000_000_000 }
    var diskTotalGB: Double { Double(max(diskTotalBytes, 0)) / 1_000_000_000 }
}

final class SystemStatsService: ObservableObject {
    @Published private(set) var stats: SystemStats?

    private var isMonitoring = false
    private var memoryTimer: Timer?
    private var diskTimer: Timer?
    private var previousCPU: CPUTicks?
    private var diskFreeBytes: Int64 = 0
    private var diskTotalBytes: Int64 = 0
    private let queue = DispatchQueue(label: "perch.system-stats", qos: .utility)

    func setMonitoring(_ monitoring: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard monitoring != isMonitoring else { return }
        isMonitoring = monitoring
        if monitoring {
            refreshMemoryAndCPU()
            refreshDisk()
            startTimers()
        } else {
            stopTimers()
        }
    }

    private func startTimers() {
        let memoryTimer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            self?.refreshMemoryAndCPU()
        }
        memoryTimer.tolerance = 0.25
        RunLoop.main.add(memoryTimer, forMode: .common)
        self.memoryTimer = memoryTimer

        let diskTimer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            self?.refreshDisk()
        }
        diskTimer.tolerance = 5
        RunLoop.main.add(diskTimer, forMode: .common)
        self.diskTimer = diskTimer
    }

    private func stopTimers() {
        memoryTimer?.invalidate()
        memoryTimer = nil
        diskTimer?.invalidate()
        diskTimer = nil
    }

    private func refreshMemoryAndCPU() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard isMonitoring else { return }
        let previous = previousCPU
        queue.async { [weak self] in
            let memory = MemoryReader.read()
            let cpu = CPUReader.read()
            DispatchQueue.main.async {
                guard let self, self.isMonitoring else { return }
                if let cpu {
                    self.previousCPU = cpu
                }
                let percent: Double
                if let previous, let cpu {
                    percent = CPUReader.percent(previous: previous, current: cpu)
                } else {
                    percent = self.stats?.cpuPercent ?? 0
                }
                let next = SystemStats(
                    memoryUsedBytes: memory?.used ?? self.stats?.memoryUsedBytes ?? 0,
                    memoryTotalBytes: memory?.total ?? ProcessInfo.processInfo.physicalMemory,
                    cpuPercent: percent,
                    diskFreeBytes: self.diskFreeBytes,
                    diskTotalBytes: self.diskTotalBytes
                )
                if next != self.stats {
                    self.stats = next
                }
            }
        }
    }

    private func refreshDisk() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard isMonitoring else { return }
        queue.async { [weak self] in
            let disk = DiskReader.read()
            DispatchQueue.main.async {
                guard let self, self.isMonitoring, let disk else { return }
                self.diskFreeBytes = disk.free
                self.diskTotalBytes = disk.total
                if var stats = self.stats {
                    stats.diskFreeBytes = disk.free
                    stats.diskTotalBytes = disk.total
                    if stats != self.stats {
                        self.stats = stats
                    }
                }
            }
        }
    }
}

private struct CPUTicks: Equatable, Sendable {
    var user: UInt64
    var system: UInt64
    var idle: UInt64
    var nice: UInt64
}

private enum MemoryReader {
    static func read() -> (used: UInt64, total: UInt64)? {
        var info = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(host, HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        var pageSize: vm_size_t = 0
        guard host_page_size(host, &pageSize) == KERN_SUCCESS else { return nil }

        let internalPages = UInt64(info.internal_page_count)
        let purgeable = UInt64(info.purgeable_count)
        let appPages = internalPages > purgeable ? internalPages - purgeable : 0
        let usedPages = appPages + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        let used = usedPages * UInt64(pageSize)
        let total = ProcessInfo.processInfo.physicalMemory
        return (min(used, total), total)
    }
}

private enum CPUReader {
    static func read() -> CPUTicks? {
        var cpuCount: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var cpuInfoCount: mach_msg_type_number_t = 0
        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfo,
            &cpuInfoCount
        )
        guard result == KERN_SUCCESS, let cpuInfo else { return nil }
        defer {
            let size = vm_size_t(cpuInfoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: cpuInfo), size)
        }

        var ticks = CPUTicks(user: 0, system: 0, idle: 0, nice: 0)
        let stride = Int(CPU_STATE_MAX)
        for core in 0..<Int(cpuCount) {
            let base = core * stride
            ticks.user += UInt64(UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_USER)]))
            ticks.system += UInt64(UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_SYSTEM)]))
            ticks.idle += UInt64(UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_IDLE)]))
            ticks.nice += UInt64(UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_NICE)]))
        }
        return ticks
    }

    static func percent(previous: CPUTicks, current: CPUTicks) -> Double {
        let user = current.user &- previous.user
        let system = current.system &- previous.system
        let idle = current.idle &- previous.idle
        let nice = current.nice &- previous.nice
        let total = user + system + idle + nice
        guard total > 0 else { return 0 }
        let busy = user + system + nice
        return min(100, Double(busy) / Double(total) * 100)
    }
}

private enum DiskReader {
    static func read() -> (free: Int64, total: Int64)? {
        let url = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeTotalCapacityKey
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
        guard let free = values.volumeAvailableCapacityForImportantUsage else { return nil }
        let total = Int64(values.volumeTotalCapacity ?? 0)
        return (free, total)
    }
}
