import AppKit
import CoreGraphics

// Draws the app icon: the app's own beast head (horns, mane, eyes, fangs) in gold to orange on calm blue (0.3; before: bone white on rust red),
// with a gentle top-to-bottom shade. Hand-drawn here because Apple's licence does not allow SF Symbols in app
// icons; every icon INSIDE the app is an SF Symbol. Opaque for the iPhone (TestFlight refuses transparency).
// The same drawing as Shared/BeastMark.swift (a 40 grid).
// Run from the repo:  swift Tools/make-icon.swift
func head() -> CGPath {
    let p = CGMutablePath()
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    p.move(to: pt(4, 2)); p.addCurve(to: pt(11, 18), control1: pt(2, 10), control2: pt(5, 16))
    p.addLine(to: pt(9, 12)); p.addCurve(to: pt(4, 2), control1: pt(7, 9), control2: pt(6, 6)); p.closeSubpath()
    p.move(to: pt(36, 2)); p.addCurve(to: pt(29, 18), control1: pt(38, 10), control2: pt(35, 16))
    p.addLine(to: pt(31, 12)); p.addCurve(to: pt(36, 2), control1: pt(33, 9), control2: pt(34, 6)); p.closeSubpath()
    let mane: [(CGFloat, CGFloat)] = [(20, 6), (25, 10), (30, 9), (31, 15), (36, 18), (33, 23), (36, 29), (30, 30), (28, 36), (23, 34),
                                      (20, 39), (17, 34), (12, 36), (10, 30), (4, 29), (7, 23), (4, 18), (9, 15), (10, 9), (15, 10)]
    p.move(to: pt(mane[0].0, mane[0].1)); for m in mane.dropFirst() { p.addLine(to: pt(m.0, m.1)) }; p.closeSubpath()
    p.move(to: pt(12, 19)); p.addLine(to: pt(18, 21)); p.addLine(to: pt(17, 23)); p.closeSubpath()
    p.move(to: pt(28, 19)); p.addLine(to: pt(22, 21)); p.addLine(to: pt(23, 23)); p.closeSubpath()
    p.move(to: pt(15, 28)); p.addLine(to: pt(25, 28)); p.addLine(to: pt(23, 32)); p.addLine(to: pt(21, 29))
    p.addLine(to: pt(19, 29)); p.addLine(to: pt(17, 32)); p.closeSubpath()
    return p
}
func rgb(_ h: UInt32) -> CGColor { CGColor(red: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1) }
/// `tile`: the part of the canvas the coloured tile fills (1 = edge to edge, for iPhone; the Mac tile is smaller and rounded).
func draw(size: Int, tile: CGFloat, rounded: Bool, alpha: Bool) -> CGImage {
    let cs = CGColorSpaceCreateDeviceRGB()
    let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info)!
    let side = CGFloat(size) * tile, inset = (CGFloat(size) - side) / 2
    let rect = CGRect(x: inset, y: inset, width: side, height: side)
    ctx.saveGState()
    if rounded { ctx.addPath(CGPath(roundedRect: rect, cornerWidth: side * 0.2237, cornerHeight: side * 0.2237, transform: nil)); ctx.clip() } else { ctx.clip(to: rect) }
    let shade = CGGradient(colorsSpace: cs, colors: [rgb(0x30537E), rgb(0x22405F)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(shade, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
    ctx.restoreGState()
    let share: CGFloat = 0.72, s = side * share / 40, off = inset + (side - 40 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off - side * 0.01)   // flip so the grid reads top-down like an SVG
    ctx.scaleBy(x: s, y: -s)
    ctx.addPath(head()); ctx.clip(using: .evenOdd)   // the beast itself in colour: gold at the horns to orange at the chin (0.3)
    let beast = CGGradient(colorsSpace: cs, colors: [rgb(0xF6C23A), rgb(0xF07A2A)] as CFArray, locations: nil)!
    ctx.drawLinearGradient(beast, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 40), options: [])
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
func write(_ img: CGImage, _ name: String) { try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name)) }
write(draw(size: 1024, tile: 1, rounded: false, alpha: false), "icon-1024.png")
for (name, px) in [("mac-16", 16), ("mac-16@2x", 32), ("mac-32", 32), ("mac-32@2x", 64), ("mac-128", 128), ("mac-128@2x", 256), ("mac-256", 256), ("mac-256@2x", 512), ("mac-512", 512), ("mac-512@2x", 1024)] {
    write(draw(size: px, tile: 0.805, rounded: true, alpha: true), name + ".png")
}
print("wrote icons to", dir.path)
