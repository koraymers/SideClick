#!/usr/bin/env swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// SideClick için yüksek çözünürlüklü macOS uygulama ikonu (doğrudan AppIcon.icns) üretir.
/// iconutil'e bağımlı olmadan standart Apple ICNS ikili formatını (PNG chunk'ları ile) yazar.
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : FileManager.default.currentDirectoryPath + "/AppIcon.icns"

let outputURL = URL(fileURLWithPath: outputPath)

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

    // macOS standart kenar boşluğu ve yuvarlatılmış squircle gövde
    let inset = s * 0.08
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = cardRect.width * 0.225
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Arka plan koyu slate-indigo degrade
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    let bgColors = [
        CGColor(colorSpace: colorSpace, components: [0.08, 0.11, 0.20, 1.0])!,
        CGColor(colorSpace: colorSpace, components: [0.14, 0.20, 0.36, 1.0])!
    ] as CFArray
    if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGradient,
            start: CGPoint(x: s * 0.2, y: s),
            end: CGPoint(x: s * 0.8, y: 0),
            options: []
        )
    }

    // Sol yan buton çevresinde mavi parıltı
    let glowColors = [
        CGColor(colorSpace: colorSpace, components: [0.18, 0.78, 1.0, 0.38])!,
        CGColor(colorSpace: colorSpace, components: [0.18, 0.78, 1.0, 0.0])!
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: s * 0.31, y: s * 0.56),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.31, y: s * 0.56),
            endRadius: s * 0.30,
            options: []
        )
    }
    ctx.restoreGState()

    // İnce dış çerçeve parıltısı
    ctx.addPath(cardPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.16])!)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()

    // Fare gövdesi
    let mouseW = s * 0.38
    let mouseH = s * 0.58
    let mouseRect = CGRect(
        x: (s - mouseW) / 2.0 + s * 0.02,
        y: (s - mouseH) / 2.0,
        width: mouseW,
        height: mouseH
    )
    let mousePath = CGPath(roundedRect: mouseRect, cornerWidth: mouseW * 0.48, cornerHeight: mouseW * 0.48, transform: nil)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.02),
        blur: s * 0.05,
        color: CGColor(colorSpace: colorSpace, components: [0.0, 0.0, 0.0, 0.45])!
    )
    ctx.addPath(mousePath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.94, 0.96, 0.99, 1.0])!)
    ctx.fillPath()
    ctx.restoreGState()

    // Scroll tekerleği
    let wheelW = s * 0.044
    let wheelH = s * 0.11
    let wheelRect = CGRect(
        x: mouseRect.midX - wheelW / 2.0,
        y: mouseRect.maxY - s * 0.19,
        width: wheelW,
        height: wheelH
    )
    let wheelPath = CGPath(roundedRect: wheelRect, cornerWidth: wheelW / 2.0, cornerHeight: wheelW / 2.0, transform: nil)
    ctx.addPath(wheelPath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.18, 0.24, 0.36, 1.0])!)
    ctx.fillPath()

    // Sol/sağ buton ayırıcı çizgi
    ctx.move(to: CGPoint(x: mouseRect.midX, y: mouseRect.maxY - s * 0.015))
    ctx.addLine(to: CGPoint(x: mouseRect.midX, y: wheelRect.maxY + s * 0.015))
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.72, 0.78, 0.86, 1.0])!)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()

    // Parlayan 2 yan buton (SideClick vurgusu)
    let btnW = s * 0.052
    let btnH = s * 0.115
    let btnX = mouseRect.minX - btnW * 0.62

    let topSideBtn = CGRect(x: btnX, y: mouseRect.midY + s * 0.035, width: btnW, height: btnH)
    let bottomSideBtn = CGRect(x: btnX, y: mouseRect.midY - btnH - s * 0.01, width: btnW, height: btnH)

    for (idx, rect) in [topSideBtn, bottomSideBtn].enumerated() {
        let path = CGPath(roundedRect: rect, cornerWidth: btnW * 0.45, cornerHeight: btnW * 0.45, transform: nil)
        ctx.saveGState()
        let glowColor = idx == 0
            ? CGColor(colorSpace: colorSpace, components: [0.16, 0.78, 1.0, 1.0])!
            : CGColor(colorSpace: colorSpace, components: [0.36, 0.56, 1.0, 1.0])!
        ctx.setShadow(offset: .zero, blur: s * 0.035, color: glowColor)
        ctx.addPath(path)
        ctx.setFillColor(glowColor)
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

// Apple ICNS PNG icon type codes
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
print("Generated ICNS icon at \(outputURL.path) (\(icns.count) bytes)")
