import AppKit
import ServiceManagement
import SwiftUI

/// Observable state behind the menu bar item and the panel.
final class MemoryMonitor: ObservableObject {
    enum Status { case calm, attention, critical }

    /// Where an app is in the process of being closed from the panel.
    enum QuitPhase { case closing, notResponding, closed }

    @Published private(set) var memory: SystemMemory
    /// Everything running, heaviest first.
    @Published private(set) var apps: [AppUsage]
    @Published var showsAllApps = false
    @Published private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
    @Published private(set) var quitPhases: [String: QuitPhase]
    /// The row under the pointer. The list holds still while this is set,
    /// so a row never moves away just before a click.
    @Published var hoveredAppID: String? {
        didSet { if hoveredAppID == nil, oldValue != nil { refreshApps() } }
    }
    /// Apps seen coming back right after being closed.
    @Published private var reopenedAppIDs: Set<String> = []
    private var isLoadingApps = false

    init(memory: SystemMemory = .current(), apps: [AppUsage] = [], quitPhases: [String: QuitPhase] = [:]) {
        self.memory = memory
        self.apps = apps
        self.quitPhases = quitPhases
    }

    /// High swap alone is worth a look, but only memory pressure is critical.
    var status: Status {
        switch memory.pressure {
        case .critical: return .critical
        case .warning: return .attention
        case .normal: return memory.swapLevel == .high ? .attention : .calm
        }
    }

    /// Apps worth closing: the heaviest six, or all of them.
    var closableApps: [AppUsage] {
        let closable = apps.filter { availability(of: $0) == .closable }
        return showsAllApps ? closable : Array(closable.prefix(6))
    }

    /// Everything else. The short list keeps only macOS and the apps that just came back.
    var otherApps: [AppUsage] {
        apps.filter { app in
            switch availability(of: app) {
            case .closable: return false
            case .system: return true
            case .reopens, .background: return showsAllApps || reopenedAppIDs.contains(app.id)
            }
        }
    }

    func availability(of app: AppUsage) -> AppUsage.Availability {
        app.availability == .closable && reopenedAppIDs.contains(app.id) ? .reopens : app.availability
    }

    var headline: String {
        switch memory.pressure {
        case .critical: return "Memory is full"
        case .warning: return "Memory is tight"
        case .normal: return memory.swapLevel == .high ? "Swap is high" : "All good"
        }
    }

    /// What the user may notice if things stay this way. What to do about it is up to them.
    var consequence: String? {
        switch memory.pressure {
        case .critical: return "Your Mac may slow down or even freeze."
        case .warning: return "Your Mac may start to slow down."
        case .normal: return memory.swapLevel == .high ? "Your Mac may feel slower until you restart it." : nil
        }
    }

    func panelWillOpen() {
        refreshMemory()
        refreshApps()
        // It can also be changed in System Settings.
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    func panelDidClose() {
        hoveredAppID = nil // Closing the panel does not always report the pointer leaving a row.
        showsAllApps = false
        quitPhases = quitPhases.filter { $0.value != .notResponding }
    }

    func refreshMemory() {
        memory = .current()
    }

    func refreshApps() {
        guard canReplaceList else { return }
        loadApps { [weak self] apps in
            guard let self, self.canReplaceList else { return }
            self.apps = apps
        }
    }

    /// False while the pointer is on a row or a closed app is about to leave the list.
    private var canReplaceList: Bool {
        hoveredAppID == nil && !quitPhases.values.contains(.closed)
    }

    private func loadApps(completion: @escaping ([AppUsage]) -> Void) {
        guard !isLoadingApps else { return }
        isLoadingApps = true
        DispatchQueue.global(qos: .utility).async {
            let apps = AppUsage.current()
            DispatchQueue.main.async {
                self.isLoadingApps = false
                completion(apps)
            }
        }
    }

    /// Closes an app politely. If it is still open after a few seconds, the row offers Force Quit.
    func quit(_ app: AppUsage) {
        guard quitPhases[app.id] == nil else { return }
        AppQuitter.quit(app)
        waitUntilClosed(app, checksLeft: 8)
    }

    func forceQuit(_ app: AppUsage) {
        AppQuitter.forceQuit(app)
        waitUntilClosed(app, checksLeft: 8)
    }

    private func waitUntilClosed(_ app: AppUsage, checksLeft: Int) {
        if !AppQuitter.isRunning(app) {
            quitPhases[app.id] = .closed
            reopenedAppIDs.remove(app.id)
            watchForReopening(app, checksLeft: 10)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self.removeClosed(app) }
        } else if checksLeft > 0 {
            quitPhases[app.id] = .closing
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.waitUntilClosed(app, checksLeft: checksLeft - 1)
            }
        } else {
            quitPhases[app.id] = .notResponding
        }
    }

    /// Checks once a second whether something started the app again.
    private func watchForReopening(_ app: AppUsage, checksLeft: Int) {
        guard checksLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if AppQuitter.isRunning(app) {
                self.reopenedAppIDs.insert(app.id)
                self.refreshApps()
            } else {
                self.watchForReopening(app, checksLeft: checksLeft - 1)
            }
        }
    }

    /// Takes a closed app off the list and lets the next one move up.
    /// Waits while the pointer is on another row, so that row does not move.
    private func removeClosed(_ app: AppUsage) {
        guard quitPhases[app.id] == .closed else { return }
        if hoveredAppID == app.id { hoveredAppID = nil }
        guard hoveredAppID == nil, !isLoadingApps else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.removeClosed(app) }
            return
        }
        loadApps { [weak self] apps in
            guard let self else { return }
            guard self.hoveredAppID == nil || self.hoveredAppID == app.id else { return self.removeClosed(app) }
            withAnimation(.easeOut(duration: 0.2)) {
                self.apps = apps
                self.quitPhases[app.id] = nil
                self.hoveredAppID = nil
            }
        }
    }

    /// Turns on Open at Login the first time the app runs, and never again, so turning it off sticks.
    /// Waits until the app is in an Applications folder, because macOS remembers where it was.
    func enableOpenAtLoginOnFirstLaunch() {
        let key = "hasSetOpenAtLoginDefault"
        let folders = FileManager.default.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])
        guard !UserDefaults.standard.bool(forKey: key),
              folders.contains(where: { Bundle.main.bundlePath.hasPrefix($0.path + "/") }) else { return }
        try? SMAppService.mainApp.register()
        opensAtLogin = SMAppService.mainApp.status == .enabled
        UserDefaults.standard.set(true, forKey: key)
    }

    func setOpensAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSAlert(error: error).runModal()
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}
