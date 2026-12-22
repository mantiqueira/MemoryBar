import Foundation

/// Reads the background jobs installed on this Mac.
enum LaunchAgents {
    /// Executables that macOS starts again whenever they stop.
    static func alwaysRunningPrograms() -> Set<String> {
        let folders = [
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents"),
            URL(fileURLWithPath: "/Library/LaunchAgents"),
            URL(fileURLWithPath: "/Library/LaunchDaemons")
        ]
        let files = folders.flatMap {
            (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? []
        }
        return Set(files.compactMap { file in
            guard let data = try? Data(contentsOf: file),
                  let job = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
            else { return nil }
            return alwaysRunningProgram(in: job)
        })
    }

    static func alwaysRunningProgram(in job: [String: Any]) -> String? {
        guard job["KeepAlive"] as? Bool == true else { return nil }
        return job["Program"] as? String ?? (job["ProgramArguments"] as? [String])?.first
    }
}
