// Draws the app icon and writes Resources/AppIcon.icns.
//
//   swift scripts/make_icon.swift
//
// The icon is Safari's compass with a needle that forks: one tail, three
// coloured points, for one link going to one of several profiles.
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[0])
    .deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory
    .appendingPathComponent("SafariRouter-\(UUID().uuidString).iconset")
let output = root.appendingPathComponent("Resources/AppIcon.icns")

func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

/// Draws the icon in a 1024-point square; the context is scaled by the caller.
func drawIcon() {
    let canvas: CGFloat = 1024
    let center = NSPoint(x: canvas / 2, y: canvas / 2)

    // Rounded-square plate with the margins of a macOS app icon.
    let plateRect = NSRect(x: 100, y: 100, width: 824, height: 824)
    let plate = NSBezierPath(roundedRect: plateRect, xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = 24
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    color(0xF5F5F7).setFill()
    plate.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0xFFFFFF), ending: color(0xE4E6EB))?.draw(in: plate, angle: -90)

    // Compass face.
    let radius: CGFloat = 335
    let face = NSBezierPath(
        ovalIn: NSRect(
            x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    NSGradient(starting: color(0x1BC8FB), ending: color(0x1A66EE))?.draw(in: face, angle: -90)

    // Tick ring: a long tick every 30 degrees, short ones in between.
    NSColor.white.withAlphaComponent(0.9).setStroke()
    for step in 0..<72 {
        let angle = CGFloat(step) * 5 * .pi / 180
        let long = step % 6 == 0
        let outer = radius - 18
        let inner = outer - (long ? 46 : 24)
        let tick = NSBezierPath()
        tick.lineWidth = long ? 7 : 4
        tick.lineCapStyle = .round
        tick.move(to: NSPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
        tick.line(to: NSPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
        tick.stroke()
    }

    // Needle. Angles are measured from the north-east diagonal.
    func point(_ distance: CGFloat, _ degrees: CGFloat) -> NSPoint {
        let angle = (45 + degrees) * .pi / 180
        return NSPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
    }

    NSGraphicsContext.saveGraphicsState()
    let needleShadow = NSShadow()
    needleShadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
    needleShadow.shadowBlurRadius = 14
    needleShadow.shadowOffset = NSSize(width: 0, height: -6)
    needleShadow.set()

    // Tail: one white blade pointing south-west.
    let tail = NSBezierPath()
    tail.move(to: point(-250, 0))
    tail.line(to: point(48, 90))
    tail.line(to: point(48, -90))
    tail.close()
    NSColor.white.setFill()
    tail.fill()

    // Three blades fanning out towards the north-east.
    let blades: [(CGFloat, UInt32)] = [(-52, 0x34C759), (52, 0xFF9F0A), (0, 0xFF3B30)]
    for (degrees, hex) in blades {
        let blade = NSBezierPath()
        blade.move(to: point(degrees == 0 ? 262 : 232, degrees))
        blade.line(to: point(48, degrees + 90))
        blade.line(to: point(48, degrees - 90))
        blade.close()
        color(hex).setFill()
        blade.fill()
    }
    NSGraphicsContext.restoreGraphicsState()

    // Pivot.
    let pivot: CGFloat = 20
    color(0xF5F5F7).setFill()
    NSBezierPath(
        ovalIn: NSRect(x: center.x - pivot, y: center.y - pivot, width: pivot * 2, height: pivot * 2)
    ).fill()
}

func writePNG(pixels: Int, name: String) throws {
    guard
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0),
        let context = NSGraphicsContext(bitmapImageRep: bitmap)
    else { fatalError("could not create a \(pixels)px bitmap") }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()

    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("could not encode \(name)")
    }
    try data.write(to: iconset.appendingPathComponent(name))
}

try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try writePNG(pixels: size, name: "icon_\(size)x\(size).png")
    try writePNG(pixels: size * 2, name: "icon_\(size)x\(size)@2x.png")
}

try FileManager.default.createDirectory(
    at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try iconutil.run()
iconutil.waitUntilExit()

// A plain PNG of the same drawing, for the README.
let preview = root.appendingPathComponent("Resources/AppIcon.png")
try? FileManager.default.removeItem(at: preview)
try FileManager.default.copyItem(
    at: iconset.appendingPathComponent("icon_128x128@2x.png"), to: preview)
try? FileManager.default.removeItem(at: iconset)

guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote \(output.path)")
