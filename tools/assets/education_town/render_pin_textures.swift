#!/usr/bin/env swift
// Generates 512x512 painted bowling-pin albedo textures (pin_1.png .. pin_6.png)
// for Education Town's Number Skittles (T-055).
// Usage: swift tools/assets/education_town/render_pin_textures.swift [out_dir]
import AppKit
import Foundation

let outDir = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "game/assets/bowling_pack"

try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let size = 512

func renderPin(label: String, outPath: String) {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    let baseCtx = NSGraphicsContext(bitmapImageRep: rep)!
    let cg = baseCtx.cgContext
    // Flip to top-down UV coordinates (v = 0 at top of pin, v = 1 at base) and inform AppKit text drawing.
    cg.translateBy(x: 0, y: CGFloat(size))
    cg.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)

    // 1. Warm ivory-white bowling pin body with subtle lacquer vertical gradient.
    let colors = [
        NSColor(calibratedRed: 0.99, green: 0.98, blue: 0.95, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.96, green: 0.95, blue: 0.91, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.90, green: 0.88, blue: 0.84, alpha: 1.0).cgColor,
    ] as CFArray
    let locs: [CGFloat] = [0.0, 0.72, 1.0]
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locs)!
    cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: CGFloat(size)), options: [])

    // 2. Classic twin crimson-red neck stripes (h = 66%..75% -> v = 0.25..0.34).
    let redColor = NSColor(calibratedRed: 0.86, green: 0.13, blue: 0.14, alpha: 1.0)
    let darkRed = NSColor(calibratedRed: 0.56, green: 0.06, blue: 0.08, alpha: 1.0)
    let stripes: [(CGFloat, CGFloat)] = [(0.252, 0.032), (0.304, 0.032)]
    for (vTop, vH) in stripes {
        let y = vTop * CGFloat(size)
        let h = vH * CGFloat(size)
        redColor.setFill()
        NSRect(x: 0, y: y, width: CGFloat(size), height: h).fill()
        darkRed.setFill()
        NSRect(x: 0, y: y, width: CGFloat(size), height: 2.0).fill()
        NSRect(x: 0, y: y + h - 2.0, width: CGFloat(size), height: 2.0).fill()
    }

    // Subtle dark base rim (bottom 3%).
    NSColor(calibratedRed: 0.22, green: 0.22, blue: 0.24, alpha: 1.0).setFill()
    NSRect(x: 0, y: 0.972 * CGFloat(size), width: CGFloat(size), height: 0.028 * CGFloat(size)).fill()

    // 3. Painted number on both front (u = 0.25) and back (u = 0.75) of the belly (v = 0.63).
    if !label.isEmpty {
        let font = NSFont(name: "Arial Rounded MT Bold", size: 205)
            ?? NSFont.systemFont(ofSize: 205, weight: .black)
        let strokeAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(calibratedRed: 0.90, green: 0.13, blue: 0.13, alpha: 1.0),
            .strokeColor: NSColor(calibratedRed: 0.10, green: 0.11, blue: 0.15, alpha: 1.0),
            .strokeWidth: -5.5,
        ]
        let attrStr = NSAttributedString(string: label, attributes: strokeAttrs)
        let strSize = attrStr.size()
        let centerY = 0.635 * CGFloat(size)
        for uCenter: CGFloat in [0.25, 0.75] {
            let cx = uCenter * CGFloat(size)
            // Soft circular badge behind the number so it pops like painted carnival lettering.
            let badgeR: CGFloat = 104.0
            let badgeRect = NSRect(x: cx - badgeR, y: centerY - badgeR, width: badgeR * 2, height: badgeR * 2)
            NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.80, alpha: 0.55).setFill()
            NSBezierPath(ovalIn: badgeRect).fill()
            NSColor(calibratedRed: 0.86, green: 0.13, blue: 0.14, alpha: 0.85).setStroke()
            let ring = NSBezierPath(ovalIn: badgeRect.insetBy(dx: 4, dy: 4))
            ring.lineWidth = 5.0
            ring.stroke()

            let drawPt = NSPoint(x: cx - strSize.width * 0.5, y: centerY - strSize.height * 0.53)
            attrStr.draw(at: drawPt)
        }
    }

    NSGraphicsContext.restoreGraphicsState()
    let data = rep.representation(using: .png, properties: [:])!
    try! data.write(to: URL(fileURLWithPath: outPath))
}

for n in 1...6 {
    renderPin(label: "\(n)", outPath: "\(outDir)/pin_\(n).png")
}
renderPin(label: "", outPath: "\(outDir)/pin_blank.png")
print("Rendered 7 bowling pin textures to \(outDir)")
