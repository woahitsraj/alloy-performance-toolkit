// SPDX-License-Identifier: GPL-3.0-only
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current = context
        let factor = CGFloat(pixels) / 1024
        context.cgContext.scaleBy(x: factor, y: factor)
        let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
                                xRadius: 182, yRadius: 182)
        let night = NSColor(srgbRed: 0.04, green: 0.06, blue: 0.15, alpha: 1)
        let violet = NSColor(srgbRed: 0.32, green: 0.24, blue: 0.86, alpha: 1)
        let mint = NSColor(srgbRed: 0.36, green: 1, blue: 0.86, alpha: 1)
        NSGradient(starting: night, ending: violet)!.draw(in: tile, angle: 58)
        for x in [290, 528] {
            let arrow = NSBezierPath()
            arrow.move(to: NSPoint(x: x, y: 328))
            arrow.line(to: NSPoint(x: x + 180, y: 512))
            arrow.line(to: NSPoint(x: x, y: 696))
            arrow.lineWidth = 110
            arrow.lineJoinStyle = .round
            arrow.lineCapStyle = .round
            (x == 290 ? mint : NSColor.white).setStroke()
            arrow.stroke()
        }
        NSGraphicsContext.current = nil
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
