import Foundation
import AppKit

public enum FotoSegnaposto {
    public static func jpeg(larghezza: Int = 600, altezza: Int = 750) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: larghezza, pixelsHigh: altezza, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let w = CGFloat(larghezza), h = CGFloat(altezza)
        NSColor(srgbRed: 0.80, green: 0.85, blue: 0.90, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: w, height: h).fill()
        NSColor(srgbRed: 0.45, green: 0.52, blue: 0.62, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: w * 0.30, y: h * 0.42, width: w * 0.40, height: w * 0.46)).fill()
        NSBezierPath(ovalIn: NSRect(x: w * 0.08, y: -h * 0.30, width: w * 0.84, height: h * 0.66)).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) ?? Data()
    }
}
