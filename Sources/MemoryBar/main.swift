import AppKit

let arguments = CommandLine.arguments

if arguments.contains("--print") {
    DeveloperTools.printReadings()
} else if let index = arguments.firstIndex(of: "--snapshot"), arguments.indices.contains(index + 1) {
    try DeveloperTools.renderSnapshots(to: URL(fileURLWithPath: arguments[index + 1]))
} else {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
