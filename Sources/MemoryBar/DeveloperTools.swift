import AppKit
import SwiftUI

/// Command-line helpers for checking the numbers and rendering the README images.
enum DeveloperTools {
    /// `--print`: current readings as text.
    static func printReadings() {
        let memory = SystemMemory.current()
        print("Memory \(formatBytes(memory.used)) of \(formatBytes(memory.total)), swap \(formatBytes(memory.swapUsed)), pressure \(memory.pressure)")
        AppUsage.current().forEach { print(formatBytes($0.bytes), $0.name, $0.availability) }
    }

    /// `--snapshot <folder>`: renders the panel with sample data, never the user's own apps.
    static func renderSnapshots(to folder: URL) throws {
        _ = NSApplication.shared
        let calm = SystemMemory(total: 16 * bytesPerGB, used: 9.8 * bytesPerGB, swapUsed: 0.6 * bytesPerGB, pressure: .normal)
        let critical = SystemMemory(total: 16 * bytesPerGB, used: 15.4 * bytesPerGB, swapUsed: 8.4 * bytesPerGB, pressure: .critical)

        try render(calm, .aqua, to: folder.appendingPathComponent("calm-light.png"))
        try render(calm, .darkAqua, to: folder.appendingPathComponent("calm-dark.png"))
        try render(calm, .aqua, hovered: "Mail", to: folder.appendingPathComponent("quit-light.png"))
        try render(calm, .darkAqua, hovered: "Mail", to: folder.appendingPathComponent("quit-dark.png"))
        try render(critical, .aqua, to: folder.appendingPathComponent("critical-light.png"))
        try render(critical, .darkAqua, to: folder.appendingPathComponent("critical-dark.png"))
    }

    private static let sampleApps: [AppUsage] = [
        sample("Safari", "/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app", 3.1),
        sample("Photos", "/System/Applications/Photos.app", 1.8),
        sample("Mail", "/System/Applications/Mail.app", 1.2),
        sample("Music", "/System/Applications/Music.app", 0.8),
        sample("Messages", "/System/Applications/Messages.app", 0.5),
        sample("Notes", "/System/Applications/Notes.app", 0.3),
        AppUsage(id: AppUsage.systemID, name: "macOS (estimate)", bundlePath: nil, bytes: 2.4 * bytesPerGB, availability: .system)
    ]

    private static func sample(_ name: String, _ path: String, _ gigabytes: Double) -> AppUsage {
        AppUsage(id: name, name: name, bundlePath: path, bytes: gigabytes * bytesPerGB)
    }

    private static func render(_ memory: SystemMemory, _ appearance: NSAppearance.Name, hovered: String? = nil, to url: URL) throws {
        let monitor = MemoryMonitor(memory: memory, apps: sampleApps)
        monitor.hoveredAppID = hovered
        let panel = PanelView(monitor: monitor)
            .background(Color(nsColor: .windowBackgroundColor))
        let view = NSHostingView(rootView: panel)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        let size = view.bounds.size
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return }
        bitmap.size = size
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }
}
