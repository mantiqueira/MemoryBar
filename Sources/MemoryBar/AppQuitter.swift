import AppKit

/// Finds and closes the running app behind a row in the list.
enum AppQuitter {
    /// Main app processes by row. Helpers live in nested bundles and close with their app.
    static func mainApps() -> [String: [NSRunningApplication]] {
        var result: [String: [NSRunningApplication]] = [:]
        for app in NSWorkspace.shared.runningApplications {
            guard let path = app.executableURL?.path, isMainApp(path) else { continue }
            result[AppUsage.identify(path: path).id, default: []].append(app)
        }
        return result
    }

    static func isMainApp(_ path: String) -> Bool {
        path.components(separatedBy: ".app/").count == 2
    }

    static func isRunning(_ app: AppUsage) -> Bool {
        mainApps()[app.id] != nil
    }

    /// Asks the app to quit, so it can save or show its own confirmation.
    static func quit(_ app: AppUsage) {
        mainApps()[app.id]?.forEach { $0.terminate() }
    }

    /// Ends the app immediately. Unsaved changes are lost.
    static func forceQuit(_ app: AppUsage) {
        mainApps()[app.id]?.forEach { $0.forceTerminate() }
    }
}
