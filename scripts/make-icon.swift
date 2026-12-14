// Dessine l'icône : swift scripts/make-icon.swift <dossier.iconset>
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
    }
    NSGradient(starting: NSColor(red: 0.16, green: 0.19, blue: 0.30, alpha: 1),
               ending: NSColor(red: 0.07, green: 0.08, blue: 0.14, alpha: 1))!.draw(in: box(100, 100, 824, 824, 185), angle: -90)
    // Trackpad
    NSColor(white: 1, alpha: 0.12).setFill(); box(212, 292, 600, 440, 56).fill()
    let blue = NSColor(red: 0.35, green: 0.72, blue: 1, alpha: 1), amber = NSColor(red: 1, green: 0.76, blue: 0.28, alpha: 1)
    // Curseurs des bords
    for (x, color, level) in [(CGFloat(252), blue, CGFloat(150)), (724, amber, 210)] {
        color.withAlphaComponent(0.25).setFill(); box(x, 332, 48, 250, 24).fill()
        color.setFill(); box(x, 332, 48, level, 24).fill()
        box(x, 636, 48, 48, 24).fill() // coins
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: out.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: out.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
