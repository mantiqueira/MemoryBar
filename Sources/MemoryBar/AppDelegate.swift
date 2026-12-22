import AppKit
import SwiftUI

/// Owns the menu bar item and the popover.
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private static let refreshInterval: TimeInterval = 5
    private static let statusItemName = "MemoryBar"

    private let monitor = MemoryMonitor()
    private let popover = NSPopover()
    private var statusItem: NSStatusItem?
    private var timer: Timer?
    private var outsideClickMonitor: Any?
    private var lastCloseTime = Date.distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpStatusItem()
        setUpPopover()
        monitor.enableOpenAtLoginOnFirstLaunch()
        monitor.refreshApps()
        refresh()

        let timer = Timer(timeInterval: Self.refreshInterval, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func setUpStatusItem() {
        // On first launch, start near the clock so the item does not land behind the notch.
        // After that, macOS remembers wherever the user drags it.
        let positionKey = "NSStatusItem Preferred Position \(Self.statusItemName)"
        if UserDefaults.standard.object(forKey: positionKey) == nil {
            UserDefaults.standard.set(200, forKey: positionKey)
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = Self.statusItemName
        item.button?.image = NSImage(systemSymbolName: "memorychip", accessibilityDescription: "Memory")
        item.button?.imagePosition = .imageLeading
        item.button?.target = self
        item.button?.action = #selector(togglePopover)
        item.button?.sendAction(on: .leftMouseDown)
        statusItem = item
    }

    private func setUpPopover() {
        let controller = NSHostingController(rootView: PanelView(monitor: monitor))
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.delegate = self
    }

    func popoverDidClose(_ notification: Notification) {
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        outsideClickMonitor = nil
        lastCloseTime = Date()
        monitor.panelDidClose()
    }

    func applicationDidResignActive(_ notification: Notification) {
        popover.performClose(nil)
    }

    private func refresh() {
        monitor.refreshMemory()
        // Listing processes costs more, so it only repeats while the panel is open.
        if popover.isShown { monitor.refreshApps() }
        updateStatusItem()
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button else { return }
        let memory = monitor.memory
        let swap = formatBytes(memory.swapUsed)

        var title = " \(Int((memory.usedFraction * 100).rounded()))%"
        if memory.swapLevel == .high { title += "  swap \(swap)" }

        var attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        ]
        attributes[.foregroundColor] = monitor.status.nsColor
        button.attributedTitle = NSAttributedString(string: title, attributes: attributes)
        button.contentTintColor = monitor.status.nsColor
        button.toolTip = "\(monitor.headline). Swap: \(swap)"
    }

    @objc private func togglePopover() {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        // A click on the menu bar item also counts as a click outside, which has just closed the panel.
        guard Date().timeIntervalSince(lastCloseTime) > 0.3 else { return }
        monitor.panelWillOpen()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
        popover.contentViewController?.view.window?.makeKey()
        // A transient popover misses clicks in other apps when macOS does not activate this one.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.popover.performClose(nil)
        }
    }
}
