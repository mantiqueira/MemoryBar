import XCTest
@testable import MemoryBar

final class MemoryBarTests: XCTestCase {
    private let sealedVolume = "/System/Volumes/Preboot/Cryptexes/App"

    func testOnlyProtectedFoldersCountAsMacOS() {
        for path in ["/usr/libexec/trustd", "/bin/zsh", "/System/iOSSupport/System/Library/x",
                     "/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder", sealedVolume + "/usr/libexec/x"] {
            XCTAssertEqual(AppUsage.identify(path: path).availability, .system, path)
        }
        for path in ["/usr/local/bin/x", "/System/Volumes/Data/usr/local/bin/x", "/private/tmp/x", ""] {
            XCTAssertEqual(AppUsage.identify(path: path).availability, .background, path)
        }
    }

    func testHelpersBelongToTheOutermostApp() {
        let helper = "/Applications/Foo.app/Contents/Frameworks/Foo Helper.app/Contents/MacOS/Foo Helper"
        XCTAssertEqual(AppUsage.identify(path: helper).name, "Foo")
        XCTAssertFalse(AppQuitter.isMainApp(helper))
        XCTAssertTrue(AppQuitter.isMainApp("/Applications/Foo.app/Contents/MacOS/Foo"))
        XCTAssertEqual(AppUsage.identify(path: sealedVolume + "/System/Applications/Safari.app/Contents/MacOS/Safari").name, "Safari")
    }

    func testAlwaysRunningJobs() {
        XCTAssertEqual(LaunchAgents.alwaysRunningProgram(in: ["KeepAlive": true, "ProgramArguments": ["/a", "-b"]]), "/a")
        XCTAssertNil(LaunchAgents.alwaysRunningProgram(in: ["KeepAlive": false, "Program": "/a"]))
        XCTAssertNil(LaunchAgents.alwaysRunningProgram(in: ["KeepAlive": ["SuccessfulExit": false], "Program": "/a"]))
    }

    func testSwapLevelScalesWithMemory() {
        XCTAssertEqual(SwapLevel(swapUsed: 1, total: 16), .low)
        XCTAssertEqual(SwapLevel(swapUsed: 2, total: 16), .medium)
        XCTAssertEqual(SwapLevel(swapUsed: 6, total: 16), .high)
        XCTAssertEqual(SwapLevel(swapUsed: 6, total: 64), .low)
    }

    func testGroupsInTheShortAndFullLists() {
        func app(_ id: String, _ availability: AppUsage.Availability) -> AppUsage {
            AppUsage(id: id, name: id, bundlePath: nil, bytes: 1, availability: availability)
        }
        let apps = (1...8).map { app("app\($0)", .closable) } + [app("tool", .background), app(AppUsage.systemID, .system)]
        let monitor = MemoryMonitor(apps: apps)
        XCTAssertEqual(monitor.closableApps.count, 6)
        XCTAssertEqual(monitor.otherApps.map(\.id), [AppUsage.systemID])
        monitor.showsAllApps = true
        XCTAssertEqual(monitor.closableApps.count, 8)
        XCTAssertEqual(monitor.otherApps.count, 2)
    }

    func testByteFormatting() {
        XCTAssertEqual(formatBytes(512 * bytesPerMB), "512 MB")
        XCTAssertEqual(formatBytes(1.5 * bytesPerGB), "1.5 GB")
    }
}
