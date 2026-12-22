import Darwin
import Foundation

/// Kernel memory pressure, the same signal macOS uses to decide when to act.
enum MemoryPressure {
    case normal, warning, critical

    init(kernelLevel: Int32) {
        switch kernelLevel {
        case 4...: self = .critical
        case 2...: self = .warning
        default: self = .normal
        }
    }
}

/// How much memory has spilled to disk, relative to how much the Mac has.
enum SwapLevel: String {
    case low, medium, high

    static let mediumFraction = 1.0 / 8
    static let highFraction = 1.0 / 3

    init(swapUsed: Double, total: Double) {
        if swapUsed >= total * Self.highFraction {
            self = .high
        } else if swapUsed >= total * Self.mediumFraction {
            self = .medium
        } else {
            self = .low
        }
    }
}

/// A snapshot of system-wide memory use.
struct SystemMemory {
    var total: Double
    var used: Double
    var swapUsed: Double
    var pressure: MemoryPressure

    var usedFraction: Double { total > 0 ? used / total : 0 }
    var swapLevel: SwapLevel { SwapLevel(swapUsed: swapUsed, total: total) }

    static func current() -> SystemMemory {
        SystemMemory(
            total: Double(ProcessInfo.processInfo.physicalMemory),
            used: usedBytes(),
            swapUsed: Double(sysctl("vm.swapusage", default: xsw_usage()).xsu_used),
            pressure: MemoryPressure(kernelLevel: sysctl("kern.memorystatus_vm_pressure_level", default: Int32(1)))
        )
    }

    /// Same formula as Activity Monitor: app memory + wired + compressed.
    private static func usedBytes() -> Double {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }

        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }

        let pages = Double(stats.internal_page_count) - Double(stats.purgeable_count)
            + Double(stats.wire_count) + Double(stats.compressor_page_count)
        return pages * Double(vm_kernel_page_size)
    }

    private static func sysctl<T: BitwiseCopyable>(_ name: String, default fallback: T) -> T {
        var value = fallback
        var size = MemoryLayout<T>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? value : fallback
    }
}
