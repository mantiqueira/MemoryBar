import Darwin
import Foundation

/// Low-level access to running processes.
enum ProcessTable {
    struct Entry {
        let pid: pid_t
        let residentBytes: Double
        /// Path the process reports about itself. Good enough for a label, not for trust.
        let reportedPath: String
    }

    /// Every process, including those owned by the system.
    static func entries() -> [Entry] {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-axo", "pid=,rss=,comm="]
        process.standardOutput = output
        guard (try? process.run()) != nil else { return [] }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        return String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { line in
            let fields = line.split(separator: " ", maxSplits: 2)
            guard fields.count == 3, let pid = pid_t(fields[0]), let kilobytes = Double(fields[1]) else { return nil }
            return Entry(pid: pid, residentBytes: kilobytes * 1024, reportedPath: String(fields[2]))
        }
    }

    /// Physical footprint, the number Activity Monitor shows. Nil when macOS denies access.
    static func footprint(of pid: pid_t) -> Double? {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V2, $0)
            }
        }
        return result == 0 ? Double(info.ri_phys_footprint) : nil
    }

    static func isRunning(_ pid: pid_t) -> Bool {
        kill(pid, 0) == 0 || errno == EPERM
    }

    /// Executable path of the app responsible for a process, or of the process itself.
    static func owningPath(of pid: pid_t) -> String {
        if let owner = responsiblePID?(pid), owner > 1, owner != pid {
            let ownerPath = path(of: owner)
            if !ownerPath.isEmpty { return ownerPath }
        }
        return path(of: pid)
    }

    private static func path(of pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 ? String(cString: buffer) : ""
    }

    /// Private libSystem function that links a helper to its app. Looked up at runtime,
    /// so if Apple removes it, helpers are matched by their own path instead.
    private static let responsiblePID: (@convention(c) (pid_t) -> pid_t)? = {
        let defaultHandle = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
        guard let symbol = dlsym(defaultHandle, "responsibility_get_pid_responsible_for_pid") else { return nil }
        return unsafeBitCast(symbol, to: (@convention(c) (pid_t) -> pid_t).self)
    }()
}
