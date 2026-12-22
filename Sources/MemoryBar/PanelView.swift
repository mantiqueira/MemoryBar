import SwiftUI

/// The panel under the menu bar item. Neutral by default: color only appears when something needs attention.
struct PanelView: View {
    @ObservedObject var monitor: MemoryMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            summary.padding(.top, 14)
            appList.padding(.top, 22)
            Divider().padding(.top, 16).padding(.bottom, 10)
            footer
        }
        .font(.system(size: 13))
        .padding(16)
        .frame(width: 320)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 7) {
                if let color = monitor.status.color {
                    Circle().fill(color).frame(width: 8, height: 8).accessibilityHidden(true)
                }
                Text(monitor.headline).font(.system(size: 15, weight: .semibold))
            }
            if let consequence = monitor.consequence {
                Text(consequence).foregroundStyle(.secondary)
            }
        }
    }

    private var summary: some View {
        let memory = monitor.memory
        let isSwapHigh = memory.swapLevel == .high
        return VStack(spacing: 0) {
            LabeledValue("Memory", "\(formatBytes(memory.used)) of \(formatBytes(memory.total))")
            UsageBar(
                fraction: memory.usedFraction,
                color: memory.pressure == .normal ? nil : monitor.status.color
            )
            .padding(.top, 7)
            LabeledValue("Swap, \(memory.swapLevel.rawValue)", formatBytes(memory.swapUsed), isEmphasized: isSwapHigh)
                .padding(.top, 12)
        }
    }

    private var appList: some View {
        VStack(alignment: .leading, spacing: 0) {
            if monitor.showsAllApps {
                // Reaches the panel edges so row highlights and the scroll bar are not clipped.
                FadingScrollView(maxHeight: 340) { groups.padding(.horizontal, 16) }
                    .padding(.horizontal, -16)
            } else {
                groups
            }
            Button(monitor.showsAllApps ? "Show Less" : "Show All") { monitor.showsAllApps.toggle() }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .padding(.top, 10)
        }
    }

    private var groups: some View {
        VStack(alignment: .leading, spacing: 18) {
            group(monitor.showsAllApps ? "All apps" : "Top apps", monitor.closableApps)
            if !monitor.otherApps.isEmpty {
                group("Can't be closed here", monitor.otherApps)
            }
        }
    }

    private func group(_ title: String, _ apps: [AppUsage]) -> some View {
        let largest = max(monitor.apps.map(\.bytes).max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 0) {
            Text(title).fontWeight(.semibold).padding(.bottom, 4)
            ForEach(apps) { app in
                AppRow(monitor: monitor, app: app, fraction: app.bytes / largest)
            }
        }
    }

    private var footer: some View {
        HStack {
            Button("Open Activity Monitor") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            Spacer()
            Menu {
                Group {
                    Toggle(isOn: Binding(
                        get: { monitor.opensAtLogin },
                        set: { monitor.setOpensAtLogin($0) }
                    )) {
                        Label("Open at Login", systemImage: "arrow.right.circle")
                    }
                    Button { NSWorkspace.shared.open(repositoryURL) } label: {
                        Label("Star on GitHub", systemImage: "star")
                    }
                    Divider()
                    Button { NSApp.terminate(nil) } label: {
                        Label("Quit MemoryBar", systemImage: "power")
                    }
                }
                .labelStyle(.titleAndIcon)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Options")
        }
    }
}

private let repositoryURL = URL(string: "https://github.com/mantiqueira/MemoryBar")!

private struct LabeledValue: View {
    let label: String
    let value: String
    let isEmphasized: Bool

    init(_ label: String, _ value: String, isEmphasized: Bool = false) {
        self.label = label
        self.value = value
        self.isEmphasized = isEmphasized
    }

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .monospacedDigit()
                .fontWeight(isEmphasized ? .semibold : .regular)
                .foregroundStyle(isEmphasized ? .primary : .secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct AppRow: View {
    @ObservedObject var monitor: MemoryMonitor
    let app: AppUsage
    let fraction: Double

    private var phase: MemoryMonitor.QuitPhase? { monitor.quitPhases[app.id] }
    private var isHovered: Bool { monitor.hoveredAppID == app.id }
    private var availability: AppUsage.Availability { monitor.availability(of: app) }
    private var isClosable: Bool { availability == .closable }

    var body: some View {
        HStack(spacing: 8) {
            icon.frame(width: 18, height: 18)
            Text(app.name).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 4)
            trailing
        }
        .opacity(phase == .closed ? 0.45 : 1)
        .frame(height: 27)
        .background {
            RoundedRectangle(cornerRadius: 6)
                .fill(.primary.opacity(isHovered && isClosable ? 0.06 : 0))
                .padding(.horizontal, -8)
        }
        .contentShape(Rectangle())
        .onHover { inside in
            if inside {
                monitor.hoveredAppID = app.id
            } else if isHovered {
                monitor.hoveredAppID = nil
            }
        }
        .contextMenu {
            if isClosable || availability == .reopens {
                Button("Close \(app.name)") { monitor.quit(app) }
                Button("Force Quit \(app.name)") { monitor.forceQuit(app) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityActions {
            if isClosable { Button("Close") { monitor.quit(app) } }
        }
    }

    /// Memory use at rest. On hover it makes way for Close, then for the progress of closing.
    @ViewBuilder private var trailing: some View {
        switch phase {
        case .closing:
            Text("Closing…").foregroundStyle(.secondary)
        case .closed:
            Text("Closed").foregroundStyle(.secondary)
        case .notResponding:
            CloseButton(title: "Force Quit") { monitor.forceQuit(app) }
                .help("Close \(app.name) now. Unsaved changes will be lost.")
        case nil:
            if isHovered, let reason = availability.reasonNotToClose {
                Text(reason).foregroundStyle(.secondary)
            } else if isHovered {
                CloseButton(title: "Close") { monitor.quit(app) }
            } else {
                UsageBar(fraction: fraction, opacity: 0.35, height: 3).frame(width: 48)
                Text(formatBytes(app.bytes))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .trailing)
            }
        }
    }

    @ViewBuilder private var icon: some View {
        if let path = app.bundlePath {
            Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable()
        } else {
            Image(systemName: app.id == AppUsage.systemID ? "apple.logo" : "terminal")
                .foregroundStyle(.secondary)
        }
    }
}

private struct CloseButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "xmark").font(.system(size: 9, weight: .semibold))
                Text(title)
            }
            // Fills the row height, for a larger target than the label.
            .padding(.leading, 12)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct UsageBar: View {
    let fraction: Double
    var color: Color?
    var opacity = 0.55
    var height: CGFloat = 5

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.09))
                Capsule()
                    .fill(color ?? .primary.opacity(opacity))
                    .frame(width: max(height, geometry.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A scroll view that fades where there is more to see.
private struct FadingScrollView<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: Content
    @State private var frame = CGRect.zero

    private var height: CGFloat { frame.height > 0 ? min(frame.height, maxHeight) : maxHeight }

    var body: some View {
        ScrollView {
            content.background(GeometryReader { geometry in
                Color.clear.onChange(of: geometry.frame(in: .named("scroll")), initial: true) { frame = $1 }
            })
        }
        .coordinateSpace(name: "scroll")
        .frame(height: height)
        .mask {
            VStack(spacing: 0) {
                fade(visible: frame.minY < -1, from: .top)
                Color.black
                fade(visible: frame.maxY > height + 1, from: .bottom)
            }
        }
    }

    private func fade(visible: Bool, from edge: UnitPoint) -> some View {
        LinearGradient(
            colors: [.black.opacity(visible ? 0 : 1), .black],
            startPoint: edge, endPoint: edge == .top ? .bottom : .top
        )
        .frame(height: 36)
    }
}

extension AppUsage.Availability {
    var reasonNotToClose: String? {
        switch self {
        case .closable: return nil
        case .reopens: return "Reopens by itself"
        case .background: return "Runs in background"
        case .system: return "Needed by your Mac"
        }
    }
}

extension MemoryMonitor.Status {
    /// Nil when calm, so the interface stays neutral.
    var color: Color? { nsColor.map { Color(nsColor: $0) } }

    var nsColor: NSColor? {
        switch self {
        case .calm: return nil
        case .attention: return .systemOrange
        case .critical: return .systemRed
        }
    }
}
