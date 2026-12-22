import Darwin
import Foundation

/// Memory used by an app, including all of its helper processes.
struct AppUsage: Identifiable {
    static let systemID = "macos"

    /// Whether closing the row from the panel makes sense.
    enum Availability {
        case closable
        /// Something starts it again right after it closes.
        case reopens
        /// A tool or helper with no main app to close.
        case background
        /// Part of macOS.
        case system
    }

    let id: String
    let name: String
    /// Path to the app bundle, used for its icon. Nil for macOS and command-line tools.
    let bundlePath: String?
    var bytes: Double
    var availability = Availability.closable

    private var isInApplications: Bool { bundlePath?.hasPrefix("/Applications/") ?? false }

    /// Every running process grouped by the app that owns it, heaviest first.
    static func current() -> [AppUsage] {
        var groups: [String: AppUsage] = [:]
        for entry in ProcessTable.entries() where entry.pid > 0 {
            var path = ProcessTable.owningPath(of: entry.pid)
            if path.isEmpty {
                // Ended since it was listed, or already finished and waiting to be cleaned up.
                guard ProcessTable.isRunning(entry.pid), entry.residentBytes > 0 else { continue }
                // Happens when an app is updated while open. A process may misreport its own path,
                // so this never counts as macOS.
                if !isPartOfSystem(entry.reportedPath) { path = entry.reportedPath }
            }
            // macOS only shares the footprint of the user's own processes.
            // System processes fall back to resident size, so their total is an estimate.
            let bytes = ProcessTable.footprint(of: entry.pid) ?? entry.residentBytes
            let owner = identify(path: path)
            var group = groups[owner.id] ?? owner
            // When an app exists in several folders, show the one in /Applications.
            if owner.isInApplications, !group.isInApplications {
                group = AppUsage(id: owner.id, name: owner.name, bundlePath: owner.bundlePath, bytes: group.bytes)
            }
            group.bytes += bytes
            groups[owner.id] = group
        }

        let mainApps = AppQuitter.mainApps()
        let alwaysRunning = LaunchAgents.alwaysRunningPrograms()
        return groups.values.map { group in
            var app = group
            if app.availability == .closable {
                let paths = (mainApps[app.id] ?? []).compactMap { $0.executableURL?.path }
                if paths.isEmpty {
                    app.availability = .background
                } else if paths.contains(where: alwaysRunning.contains) {
                    app.availability = .reopens
                }
            }
            return app
        }
        .sorted { $0.bytes > $1.bytes }
    }

    /// True only for folders macOS protects from changes, even by an administrator.
    /// Anyone can install software in /usr/local, so it does not count.
    static func isPartOfSystem(_ path: String) -> Bool {
        // Some system software ships in a sealed volume that mirrors the normal folders.
        let sealedVolume = "/System/Volumes/Preboot/Cryptexes/App"
        let path = path.hasPrefix(sealedVolume + "/") ? String(path.dropFirst(sealedVolume.count)) : path
        let protectedFolders = ["/System/Library/", "/System/iOSSupport/", "/Library/Apple/", "/usr/", "/bin/", "/sbin/"]
        return protectedFolders.contains(where: path.hasPrefix) && !path.hasPrefix("/usr/local/")
    }

    static func identify(path: String) -> AppUsage {
        if path.isEmpty {
            return AppUsage(id: "unidentified", name: "Unidentified", bundlePath: nil, bytes: 0, availability: .background)
        }
        if isPartOfSystem(path) {
            return AppUsage(id: systemID, name: "macOS (estimate)", bundlePath: nil, bytes: 0, availability: .system)
        }
        // The outermost bundle, so "Foo.app/.../Foo Helper.app" counts as Foo.
        if let range = path.range(of: ".app/") {
            let bundle = path[..<range.lowerBound] + ".app"
            let name = ((bundle as NSString).lastPathComponent as NSString).deletingPathExtension
            // Keyed by name so copies of one app in different folders count once.
            return AppUsage(id: name.lowercased(), name: name, bundlePath: String(bundle), bytes: 0)
        }
        return AppUsage(id: path, name: (path as NSString).lastPathComponent, bundlePath: nil, bytes: 0, availability: .background)
    }
}
