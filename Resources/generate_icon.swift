#!/usr/bin/env swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// SideClick v2.0 Organic Utility App Icon generator (follows `xzhih/app-icon-skill`
/// `black-stage-mark` + `organic-blob-mark` norms: restrained Matte Obsidian-Slate stage,
/// pure soft-white organic ergonomic mouse silhouette, opaque stage-color overlays,
/// and sleek Studio Violet side-button accent pills — zero fake glass, bevel, or muddy glow).
///
/// Usage:
///   swift generate_icon.swift <output.icns> [optional-preview-1024.png] [optional-preview-64.png]
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : FileManager.default.currentDirectoryPath + "/AppIcon.icns"
let preview1024Path = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : nil
let preview64Path = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil

let outputURL = URL(fileURLWithPath: outputPath)

func makeMacOSSquircle(rect: CGRect) -> CGPath {
    // True macOS HIG continuous superellipse contour (n ≈ 4.6)
    let path = CGMutablePath()
    let cx = rect.midX
    let cy = rect.midY
    let a = rect.width * 0.5
    let b = rect.height * 0.5
    let n: CGFloat = 4.6
    let steps = 160
    for i in 0...steps {
        let t = (CGFloat(i) / CGFloat(steps)) * 2.0 * .pi
        let ct = cos(t)
        let st = sin(t)
        let px = cx + (ct >= 0 ? 1 : -1) * pow(abs(ct), 2.0 / n) * a
        let py = cy + (st >= 0 ? 1 : -1) * pow(abs(st), 2.0 / n) * b
        if i == 0 {
            path.move(to: CGPoint(x: px, y: py))
        } else {
            path.addLine(to: CGPoint(x: px, y: py))
        }
    }
    path.closeSubpath()
    return path
}

func renderIcon(pixelSize: Int) -> CGImage? {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        return nil
    }

    let s = CGFloat(pixelSize)
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // Standard macOS HIG icon grid (~82.4% body inside 1024px canvas)
    let inset = s * 0.088
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2.0, height: s - inset * 2.0)
    let cardPath = makeMacOSSquircle(rect: cardRect)

    // Layer 0: Matte Obsidian / Slate monochrome studio stage
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    let bgColors = [
        CGColor(colorSpace: colorSpace, components: [0x1E / 255.0, 0x21 / 255.0, 0x2B / 255.0, 1.0])!, // subtle top slate
        CGColor(colorSpace: colorSpace, components: [0x10 / 255.0, 0x12 / 255.0, 0x18 / 255.0, 1.0])!  // bottom obsidian
    ] as CFArray
    if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGradient,
            start: CGPoint(x: s * 0.5, y: cardRect.maxY),
            end: CGPoint(x: s * 0.5, y: cardRect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    // Crisp whisper-quiet rim hairline
    ctx.addPath(cardPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.11])!)
    ctx.setLineWidth(max(1.0, s * 0.007))
    ctx.strokePath()

    // Normalized 0...1000 space inside full canvas (Y-up CoreGraphics)
    func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
        CGPoint(x: (nx / 1000.0) * s, y: (ny / 1000.0) * s)
    }

    // Layer 1: Pure Soft-White Organic Ergonomic Mouse Silhouette (#F5F7FB)
    // Symmetrically serene, gently contoured palm base with subtle left shoulder recess for side buttons
    let mouse = CGMutablePath()
    mouse.move(to: pt(528, 782))
    // Right brow & smooth rounded side
    mouse.addCurve(to: pt(694, 520), control1: pt(644, 782), control2: pt(694, 678))
    // Right lower body flowing into lush rounded palm bottom
    mouse.addCurve(to: pt(518, 218), control1: pt(694, 344), control2: pt(636, 218))
    // Left palm base sweeping upward symmetrically
    mouse.addCurve(to: pt(354, 494), control1: pt(406, 218), control2: pt(354, 336))
    // Left upper shoulder returning seamlessly to crown
    mouse.addCurve(to: pt(528, 782), control1: pt(354, 668), control2: pt(414, 782))
    mouse.closeSubpath()

    ctx.addPath(mouse)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0xF5 / 255.0, 0xF7 / 255.0, 0xFB / 255.0, 1.0])!)
    ctx.fillPath()

    // Layer 2: Opaque stage-colored cutout overlays (no transparent holes per app-icon-gen)
    let stageCut = CGColor(colorSpace: colorSpace, components: [0x15 / 255.0, 0x17 / 255.0, 0x20 / 255.0, 1.0])!

    // Minimal machined scroll wheel capsule
    let wheelW = s * 0.052
    let wheelH = s * 0.142
    let wheelRect = CGRect(
        x: (526.0 / 1000.0) * s - wheelW / 2.0,
        y: (574.0 / 1000.0) * s,
        width: wheelW,
        height: wheelH
    )
    let wheelPath = CGPath(roundedRect: wheelRect, cornerWidth: wheelW * 0.5, cornerHeight: wheelW * 0.5, transform: nil)
    ctx.addPath(wheelPath)
    ctx.setFillColor(stageCut)
    ctx.fillPath()

    // Crisp short split line connecting wheel to crown
    ctx.move(to: CGPoint(x: wheelRect.midX, y: wheelRect.maxY + s * 0.004))
    ctx.addLine(to: CGPoint(x: wheelRect.midX, y: (786.0 / 1000.0) * s))
    ctx.setStrokeColor(stageCut)
    ctx.setLineWidth(max(1.0, s * 0.014))
    ctx.setLineCap(.round)
    ctx.strokePath()

    // Layer 3: Sleek Studio Violet Side Buttons — nestled tightly beside the left flank with clean breathing gap
    let violetTop = CGColor(colorSpace: colorSpace, components: [0x8B / 255.0, 0x6E / 255.0, 0xFF / 255.0, 1.0])!    // #8B6EFF
    let violetBottom = CGColor(colorSpace: colorSpace, components: [0xA7 / 255.0, 0x94 / 255.0, 0xFF / 255.0, 1.0])! // #A794FF

    let pillW = s * 0.048
    let pills: [(x: CGFloat, y: CGFloat, h: CGFloat, color: CGColor, angle: CGFloat)] = [
        (308, 560, 0.128, violetTop, -0.04),
        (306, 414, 0.118, violetBottom, 0.05)
    ]

    for pill in pills {
        ctx.saveGState()
        let center = pt(pill.x, pill.y)
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: pill.angle)
        let rect = CGRect(x: -pillW * 0.5, y: -(pill.h * s) * 0.5, width: pillW, height: pill.h * s)
        let path = CGPath(roundedRect: rect, cornerWidth: pillW * 0.5, cornerHeight: pillW * 0.5, transform: nil)
        ctx.addPath(path)
        ctx.setFillColor(pill.color)
        ctx.fillPath()
        ctx.restoreGState()
    }

    return ctx.makeImage()
}

func encodePNG(_ image: CGImage) -> Data? {
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
        return nil
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        return nil
    }
    return data as Data
}

func bigEndianUInt32(_ value: UInt32) -> Data {
    var be = value.bigEndian
    return Data(bytes: &be, count: 4)
}

let entries: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("icp6", 64),
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024),
    ("ic11", 32),
    ("ic12", 64),
    ("ic13", 256),
    ("ic14", 512)
]

var pngCache: [Int: Data] = [:]
var body = Data()

for (typeCode, px) in entries {
    let pngData: Data
    if let cached = pngCache[px] {
        pngData = cached
    } else {
        guard let img = renderIcon(pixelSize: px), let encoded = encodePNG(img) else {
            fputs("Failed to render \(px)px icon\n", stderr)
            exit(1)
        }
        pngCache[px] = encoded
        pngData = encoded
    }

    body.append(contentsOf: typeCode.utf8)
    body.append(bigEndianUInt32(UInt32(8 + pngData.count)))
    body.append(pngData)
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
icns.append(bigEndianUInt32(UInt32(8 + body.count)))
icns.append(body)

try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icns.write(to: outputURL, options: [.atomic])

if let p1024 = preview1024Path, let data = pngCache[1024] {
    try data.write(to: URL(fileURLWithPath: p1024), options: [.atomic])
}
if let p64 = preview64Path, let data = pngCache[64] {
    try data.write(to: URL(fileURLWithPath: p64), options: [.atomic])
}

print("Generated SideClick v2.0 organic utility ICNS at \(outputURL.path) (\(icns.count) bytes)")
