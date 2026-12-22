// Draws the app icon. Run: swift scripts/make-icon.swift
// Writes Resources/AppIcon.icns and docs/icon.png.
import AppKit

let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat(hex >> 16 & 255) / 255,
        green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255,
        alpha: alpha
    )
}

func gradient(_ stops: [(CGColor, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: space, colors: stops.map(\.0) as CFArray, locations: stops.map(\.1))!
}

/// A green ball on a dark tile, drawn on Apple's 1024 point icon grid.
func icon(pixels: Int) -> Data {
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)

    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    context.addPath(CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil))
    context.clip()
    context.drawLinearGradient(
        gradient([(color(0x2B2F2D), 0), (color(0x121413), 1)]),
        start: CGPoint(x: 512, y: tile.maxY), end: CGPoint(x: 512, y: tile.minY), options: []
    )

    let center = CGPoint(x: 512, y: 512)
    let glow = gradient([(color(0x34D77B, 0.2), 0), (color(0x34D77B, 0), 1)])
    context.drawRadialGradient(
        glow, startCenter: center, startRadius: 220, endCenter: center, endRadius: 410, options: []
    )

    let ball = CGRect(x: 252, y: 252, width: 520, height: 520)
    context.addEllipse(in: ball)
    context.clip()
    context.drawLinearGradient(
        gradient([(color(0xA6F5B4), 0), (color(0x35D07F), 0.45), (color(0x0B7F55), 1)]),
        start: CGPoint(x: 400, y: ball.maxY), end: CGPoint(x: 624, y: ball.minY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
// No 16 or 32 point versions: macOS adds a light frame around those, but scales the larger ones cleanly.
for size in [128, 256, 512] {
    try icon(pixels: size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try icon(pixels: size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
try icon(pixels: 256).write(to: URL(fileURLWithPath: "docs/icon.png"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
exit(iconutil.terminationStatus)
