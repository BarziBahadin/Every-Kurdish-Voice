// Superseded 2026-12-14: the app icon is now F3 Three waves, made by docs/design/icons/src/appicon.py. Running this overwrites it.
// Draws the app icon in code: a Kurdish sun behind a speech bubble with a voice wave.
// Run on the Mac: swift tools/make-app-icon.swift
// Writes light, dark and tinted 1024 px PNGs into the AppIcon set; Xcode makes every other size from them.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024.0
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1]
              : "EveryKurdishVoice/Assets.xcassets/AppIcon.appiconset")

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

struct Palette {
    var top: CGColor?, bottom: CGColor?  // nil: black, for the tinted icon the system colours
    var sun: CGColor, bubble: CGColor, bar: CGColor, middleBar: CGColor
}

let light = Palette(top: rgb(0x38B062), bottom: rgb(0x16692F), sun: rgb(0xFEC72E),
                    bubble: rgb(0xFFFFFF), bar: rgb(0x1E7B3A), middleBar: rgb(0xD71920))
let dark = Palette(top: rgb(0x173D24), bottom: rgb(0x08160D), sun: rgb(0xFEC72E),
                   bubble: rgb(0xEAF5EC), bar: rgb(0x1E7B3A), middleBar: rgb(0xE5322F))
let tinted = Palette(top: nil, bottom: nil, sun: rgb(0x9A9A9A),
                     bubble: rgb(0xFFFFFF), bar: rgb(0x000000, 0.85), middleBar: rgb(0x000000, 0.85))

func draw(_ p: Palette, file: String) throws {
    let context = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!  // icons must be opaque
    // Work top-down like a screen.
    context.translateBy(x: 0, y: size)
    context.scaleBy(x: 1, y: -1)

    if let top = p.top, let bottom = p.bottom {
        let gradient = CGGradient(colorsSpace: nil, colors: [top, bottom] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size), options: [])
    } else {
        context.setFillColor(rgb(0x000000))
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
    }

    // The sun of the Kurdish flag, simplified: a disc with 21 rays, up and to the right.
    let sun = CGPoint(x: 730, y: 290)
    context.setFillColor(p.sun)
    for ray in 0..<21 {
        let angle = Double(ray) / 21 * 2 * .pi
        let inner = 118.0, outer = 200.0, half = 0.075
        context.move(to: CGPoint(x: sun.x + cos(angle - half) * inner, y: sun.y + sin(angle - half) * inner))
        context.addLine(to: CGPoint(x: sun.x + cos(angle) * outer, y: sun.y + sin(angle) * outer))
        context.addLine(to: CGPoint(x: sun.x + cos(angle + half) * inner, y: sun.y + sin(angle + half) * inner))
        context.closePath()
    }
    context.fillPath()
    context.fillEllipse(in: CGRect(x: sun.x - 128, y: sun.y - 128, width: 256, height: 256))

    // The speech bubble, tail at the bottom left.
    let bubble = CGRect(x: 170, y: 340, width: 620, height: 440)
    let tail = CGMutablePath()
    tail.move(to: CGPoint(x: 250, y: 680))
    tail.addQuadCurve(to: CGPoint(x: 205, y: 870), control: CGPoint(x: 260, y: 800))
    tail.addQuadCurve(to: CGPoint(x: 420, y: 760), control: CGPoint(x: 330, y: 840))
    tail.closeSubpath()
    // A soft shadow lifts the bubble off the sun; one layer so bubble and tail cast a single shadow.
    context.saveGState()
    if p.top != nil { context.setShadow(offset: CGSize(width: 0, height: 14), blur: 30, color: rgb(0x000000, 0.25)) }
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    context.setFillColor(p.bubble)
    context.addPath(CGPath(roundedRect: bubble, cornerWidth: 170, cornerHeight: 170, transform: nil))
    context.fillPath()
    context.addPath(tail)
    context.fillPath()
    context.endTransparencyLayer()
    context.restoreGState()

    // The voice: five rounded bars, the tallest in Kurdish red.
    let heights = [130.0, 230.0, 320.0, 230.0, 130.0]
    let width = 58.0, gap = 34.0
    let total = Double(heights.count) * width + Double(heights.count - 1) * gap
    for (i, height) in heights.enumerated() {
        let x = bubble.midX - total / 2 + Double(i) * (width + gap)
        let bar = CGRect(x: x, y: bubble.midY - height / 2, width: width, height: height)
        context.addPath(CGPath(roundedRect: bar, cornerWidth: width / 2, cornerHeight: width / 2, transform: nil))
        context.setFillColor(i == 2 ? p.middleBar : p.bar)
        context.fillPath()
    }

    let image = context.makeImage()!
    let url = out.appendingPathComponent(file)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    print("wrote \(url.path)")
}

try draw(light, file: "icon-light.png")
try draw(dark, file: "icon-dark.png")
try draw(tinted, file: "icon-tinted.png")
