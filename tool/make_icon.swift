// Renders the Nafas app icon as an opaque 1024×1024 PNG.
// Usage: swift tool/make_icon.swift <output.png>
import CoreGraphics
import Foundation
import ImageIO

let size = 1024
let s = CGFloat(size)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(
  data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
    blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func gradient(_ colors: [CGColor], _ locations: [CGFloat]) -> CGGradient {
  CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations)!
}

let c = CGPoint(x: s / 2, y: s / 2)

// Night-sky background (the CoreGraphics y axis points up).
ctx.drawLinearGradient(
  gradient([rgb(0x05070F), rgb(0x17244E)], [0, 1]), start: .zero, end: CGPoint(x: 0, y: s), options: [])

// Soft glow around the orb.
ctx.drawRadialGradient(
  gradient([rgb(0x5EEAD4, 0.42), rgb(0x7DD3FC, 0.12), rgb(0x7DD3FC, 0)], [0, 0.55, 1]),
  startCenter: c, startRadius: 0, endCenter: c, endRadius: 480, options: [])

// Two breath rings.
let rings: [(radius: CGFloat, alpha: CGFloat, width: CGFloat)] = [(335, 0.18, 6), (425, 0.09, 5)]
for ring in rings {
  ctx.setStrokeColor(rgb(0xFFFFFF, ring.alpha))
  ctx.setLineWidth(ring.width)
  ctx.strokeEllipse(
    in: CGRect(x: c.x - ring.radius, y: c.y - ring.radius, width: ring.radius * 2, height: ring.radius * 2))
}

// The orb: sky-to-teal gradient with a soft highlight.
let r: CGFloat = 255
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
ctx.clip()
ctx.drawLinearGradient(
  gradient([rgb(0x7DD3FC), rgb(0x5EEAD4)], [0, 1]),
  start: CGPoint(x: c.x - r, y: c.y + r), end: CGPoint(x: c.x + r, y: c.y - r), options: [])
let h = CGPoint(x: c.x - r * 0.35, y: c.y + r * 0.45)
ctx.drawRadialGradient(
  gradient([rgb(0xFFFFFF, 0.55), rgb(0xFFFFFF, 0)], [0, 1]),
  startCenter: h, startRadius: 0, endCenter: h, endRadius: r * 1.1, options: [])
ctx.restoreGState()

let url = URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL
let dest = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
