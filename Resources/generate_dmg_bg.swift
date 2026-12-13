#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// SideClick macOS sürükle-bırak DMG kurulum penceresi için Retina (660x420 pt @2x = 1320x840 px) arka plan görseli üretir.
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : FileManager.default.currentDirectoryPath + "/dmg-background.png"

let outputURL = URL(fileURLWithPath: outputPath)

let logicalWidth: CGFloat = 660
let logicalHeight: CGFloat = 420
let scale: CGFloat = 2.0
let pixelWidth = Int(logicalWidth * scale)
let pixelHeight = Int(logicalHeight * scale)

let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

guard let ctx = CGContext(
    data: nil,
    width: pixelWidth,
    height: pixelHeight,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Failed to create CGContext\n", stderr)
    exit(1)
}

ctx.scaleBy(x: scale, y: scale)
ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)

// 1. Koyu slate-indigo arka plan degrade (SideClick uygulama ikonu ile birebir uyumlu)
let bgColors = [
    CGColor(colorSpace: colorSpace, components: [0.07, 0.10, 0.17, 1.0])!,
    CGColor(colorSpace: colorSpace, components: [0.11, 0.16, 0.28, 1.0])!
] as CFArray
if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
    ctx.drawLinearGradient(
        bgGradient,
        start: CGPoint(x: 0, y: logicalHeight),
        end: CGPoint(x: logicalWidth, y: 0),
        options: []
    )
}

// 2. Hafif merkez camgöbeği-mavi ortam parıltısı
let centerGlowColors = [
    CGColor(colorSpace: colorSpace, components: [0.16, 0.72, 1.0, 0.16])!,
    CGColor(colorSpace: colorSpace, components: [0.16, 0.72, 1.0, 0.0])!
] as CFArray
if let centerGlow = CGGradient(colorsSpace: colorSpace, colors: centerGlowColors, locations: [0.0, 1.0]) {
    ctx.drawRadialGradient(
        centerGlow,
        startCenter: CGPoint(x: logicalWidth / 2.0, y: logicalHeight - 215),
        startRadius: 0,
        endCenter: CGPoint(x: logicalWidth / 2.0, y: logicalHeight - 215),
        endRadius: 230,
        options: [.drawsBeforeStartLocation]
    )
}

// 3. İki ikon yuvası (Finder: Sol 175, 220 | Sağ 485, 220 -> CG y = 420 - 220 = 200)
let slotCenterY = logicalHeight - 220.0
let leftSlot = CGRect(x: 175 - 78, y: slotCenterY - 78, width: 156, height: 156)
let rightSlot = CGRect(x: 485 - 78, y: slotCenterY - 78, width: 156, height: 156)

for (idx, rect) in [leftSlot, rightSlot].enumerated() {
    let path = CGPath(roundedRect: rect, cornerWidth: 28, cornerHeight: 28, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, idx == 1 ? 0.055 : 0.04])!)
    ctx.fillPath()

    ctx.addPath(path)
    if idx == 1 {
        ctx.setLineDash(phase: 0, lengths: [6, 5])
        ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.24, 0.80, 1.0, 0.45])!)
    } else {
        ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.14])!)
    }
    ctx.setLineWidth(1.6)
    ctx.strokePath()
    ctx.restoreGState()
}

// 4. Sürükle-bırak yön oku (Sol yuvadan Sağ yuvaya: x = 278 -> 382)
let arrowY = slotCenterY
ctx.saveGState()
ctx.setShadow(
    offset: .zero,
    blur: 10,
    color: CGColor(colorSpace: colorSpace, components: [0.18, 0.78, 1.0, 0.55])!
)
ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.28, 0.84, 1.0, 0.95])!)
ctx.setLineWidth(4.0)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)

// Ok gövdesi
ctx.move(to: CGPoint(x: 282, y: arrowY))
ctx.addLine(to: CGPoint(x: 374, y: arrowY))
ctx.strokePath()

// Ok ucu
ctx.move(to: CGPoint(x: 356, y: arrowY + 14))
ctx.addLine(to: CGPoint(x: 376, y: arrowY))
ctx.addLine(to: CGPoint(x: 356, y: arrowY - 14))
ctx.strokePath()
ctx.restoreGState()

// 5. Üst başlık ve alt yönlendirme metni (NSGraphicsContext ile keskin tipografi)
NSGraphicsContext.saveGraphicsState()
let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
NSGraphicsContext.current = nsCtx

func drawCenteredText(
    _ text: String,
    y: CGFloat,
    font: NSFont,
    color: NSColor
) {
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: style
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let size = attrStr.size()
    let rect = CGRect(x: 0, y: y - size.height / 2.0, width: logicalWidth, height: size.height + 4)
    attrStr.draw(in: rect)
}

drawCenteredText(
    "SideClick",
    y: logicalHeight - 48,
    font: NSFont.systemFont(ofSize: 26, weight: .bold),
    color: NSColor(calibratedWhite: 0.98, alpha: 0.96)
)

drawCenteredText(
    "SideClick'i Applications klasörüne sürükleyip bırakın  •  Drag SideClick into Applications",
    y: logicalHeight - 78,
    font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
    color: NSColor(calibratedRed: 0.72, green: 0.84, blue: 0.98, alpha: 0.85)
)

drawCenteredText(
    "100% Local  •  Zero Cloud  •  Apple Silicon (arm64)",
    y: 28,
    font: NSFont.systemFont(ofSize: 11, weight: .regular),
    color: NSColor(calibratedWhite: 0.78, alpha: 0.55)
)

NSGraphicsContext.restoreGraphicsState()

guard let cgImage = ctx.makeImage() else {
    fputs("Failed to make CGImage\n", stderr)
    exit(1)
}

try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
guard let destination = CGImageDestinationCreateWithURL(outputURL as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fputs("Failed to create image destination\n", stderr)
    exit(1)
}

// 144 DPI = macOS Finder'da 660x420 pt @2x Retina boyutunda keskin görünüm!
let properties: [CFString: Any] = [
    kCGImagePropertyDPIWidth: 144.0,
    kCGImagePropertyDPIHeight: 144.0
]
CGImageDestinationAddImage(destination, cgImage, properties as CFDictionary)

guard CGImageDestinationFinalize(destination) else {
    fputs("Failed to finalize PNG\n", stderr)
    exit(1)
}

print("Generated DMG background at \(outputURL.path) (\(pixelWidth)x\(pixelHeight) @2x)")
