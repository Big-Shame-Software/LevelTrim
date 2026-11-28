#!/usr/bin/env swift
// Draws the app icon (a record with a rainbow-striped label on a magenta-to-cyan field) and writes
// .github/icon-512.png plus the Icon Composer layer Packaging/LevelTrim.icon/Assets/hero.png
// (the record alone, on transparency). Scripts/build-app.sh compiles Packaging/LevelTrim.icon
// with actool; the background, dark and tinted appearances come from icon.json.
// Run from anywhere: swift Scripts/make-icon.swift
import AppKit

func color(_ hex: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}
let plum = color(0x2A0B1E), groove = color(0x4A1E3B), cream = color(0xFFF4DE)
let rainbow = [color(0xFF2D6F), color(0xFF7A1F), color(0xFFD43B), color(0x22C7D9)]

/// `background: false` leaves out the squircle gradient, giving the record alone on transparency.
func draw(_ pixels: Int, background: Bool = true) -> Data {
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    let small = pixels <= 64
    let center = CGPoint(x: 512, y: 512)
    func disc(_ radius: CGFloat, _ fill: CGColor) {
        context.setFillColor(fill)
        context.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
    func ring(_ radius: CGFloat, _ width: CGFloat, _ stroke: CGColor) {
        context.setStrokeColor(stroke)
        context.setLineWidth(width)
        context.strokeEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
    if background {
        context.saveGState()
        context.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil))
        context.clip()
        let gradient = CGGradient(colorsSpace: nil, colors: [color(0xFF2D6F), color(0x22C7D9)] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(gradient, start: CGPoint(x: 300, y: 924), end: CGPoint(x: 724, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }
    // The record: plum body about 70% of the icon's width, with grooves at larger sizes.
    disc(300, plum)
    if !small { for radius in stride(from: 270, through: 170, by: -25) { ring(CGFloat(radius), 8, groove) } }
    // Rainbow-striped label, four equal bands, magenta at the top.
    context.saveGState()
    context.addEllipse(in: CGRect(x: center.x - 140, y: center.y - 140, width: 280, height: 280))
    context.clip()
    for (index, stripe) in rainbow.enumerated() {
        context.setFillColor(stripe)
        context.fill(CGRect(x: 372, y: 652 - CGFloat(index + 1) * 70, width: 280, height: 70))
    }
    context.restoreGState()
    ring(140, 14, plum)
    disc(small ? 30 : 22, cream)
    if !small {
        disc(10, plum)
        // One cream highlight, top left.
        context.setStrokeColor(cream)
        context.setLineWidth(22)
        context.setLineCap(.round)
        context.addArc(center: center, radius: 240, startAngle: .pi * 0.62, endAngle: .pi * 0.88, clockwise: false)
        context.strokePath()
    }
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
try draw(512).write(to: root.appending(path: ".github/icon-512.png"))
try draw(1024, background: false).write(to: root.appending(path: "Packaging/LevelTrim.icon/Assets/hero.png"))
for size in [16, 32] { try draw(size).write(to: URL(filePath: NSTemporaryDirectory()).appending(path: "LevelTrim-icon-\(size).png")) }
print("wrote .github/icon-512.png and Packaging/LevelTrim.icon/Assets/hero.png")
