#!/usr/bin/env swift
//
//  generate_icon.swift
//  Run once: swift generate_icon.swift
//  Outputs PNG files into MeteorShower/Assets.xcassets/AppIcon.appiconset/
//

import Foundation
import CoreGraphics
import ImageIO
import CoreText

// ── Output sizes ────────────────────────────────────────────────────────────

let outputDir = "MeteorShower/Assets.xcassets/AppIcon.appiconset"
let sizes: [(name: String, px: Int)] = [
    ("AppIcon-1024", 1024),
    ("AppIcon-512",  512),
    ("AppIcon-256",  256),
    ("AppIcon-128",  128),
    ("AppIcon-64",   64),
    ("AppIcon-32",   32),
    ("AppIcon-16",   16),
]

// ── Drawing ─────────────────────────────────────────────────────────────────

func drawIcon(in ctx: CGContext, size: CGFloat) {
    let w = size
    let h = size

    // Background — deep space black with faint purple radial bloom
    ctx.saveGState()
    let bgSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let bgColors = [
        CGColor(colorSpace: bgSpace, components: [0.07, 0.03, 0.16, 1.0])!,
        CGColor(colorSpace: bgSpace, components: [0.01, 0.00, 0.04, 1.0])!,
    ] as CFArray
    let bgLocs: [CGFloat] = [0, 1]
    let bgGrad = CGGradient(colorsSpace: bgSpace, colors: bgColors, locations: bgLocs)!
    ctx.drawRadialGradient(
        bgGrad,
        startCenter: CGPoint(x: w * 0.45, y: h * 0.45), startRadius: 0,
        endCenter:   CGPoint(x: w * 0.45, y: h * 0.45), endRadius: w * 0.75,
        options: [.drawsAfterEndLocation, .drawsBeforeStartLocation]
    )
    ctx.restoreGState()

    // Stars — fixed positions so icon is deterministic
    let stars: [(CGFloat, CGFloat, CGFloat)] = [
        (0.08, 0.12, 1.2), (0.18, 0.72, 0.9), (0.28, 0.22, 1.5),
        (0.72, 0.08, 1.1), (0.88, 0.18, 0.8), (0.92, 0.62, 1.3),
        (0.60, 0.88, 1.0), (0.42, 0.55, 0.7), (0.05, 0.45, 1.0),
        (0.82, 0.78, 1.4), (0.50, 0.10, 0.9), (0.14, 0.90, 1.1),
        (0.76, 0.40, 0.8), (0.35, 0.95, 1.2), (0.95, 0.35, 0.7),
    ]
    for (sx, sy, sr) in stars {
        let r = sr * w / 300
        ctx.saveGState()
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.65))
        ctx.fillEllipse(in: CGRect(x: sx*w - r, y: sy*h - r, width: r*2, height: r*2))
        ctx.restoreGState()
    }

    // ── Helper: draw one meteor streak ───────────────────────────────────────
    func meteor(hx: CGFloat, hy: CGFloat, tx: CGFloat, ty: CGFloat,
                coreW: CGFloat, glowW: CGFloat, alpha: CGFloat) {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        // Soft glow
        for (lw, a) in [(glowW*2.5, alpha*0.06), (glowW*1.5, alpha*0.13),
                         (glowW*1.0, alpha*0.22)] {
            ctx.saveGState()
            ctx.setStrokeColor(CGColor(colorSpace: cs,
                                        components: [1.0, 0.60, 0.15, a])!)
            ctx.setLineWidth(lw)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: hx, y: hy))
            ctx.addLine(to: CGPoint(x: tx, y: ty))
            ctx.strokePath()
            ctx.restoreGState()
        }
        // Gradient trail (transparent tail → bright head)
        let trailColors = [
            CGColor(colorSpace: cs, components: [1.0, 0.85, 0.50, 0.0])!,
            CGColor(colorSpace: cs, components: [1.0, 0.80, 0.25, alpha*0.5])!,
            CGColor(colorSpace: cs, components: [1.0, 0.92, 0.70, alpha])!,
        ] as CFArray
        let trailLocs: [CGFloat] = [0, 0.55, 1.0]
        let grad = CGGradient(colorsSpace: cs, colors: trailColors, locations: trailLocs)!
        ctx.saveGState()
        ctx.setLineWidth(coreW)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: tx, y: ty))
        ctx.addLine(to: CGPoint(x: hx, y: hy))
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        ctx.drawLinearGradient(grad,
            start: CGPoint(x: tx, y: ty), end: CGPoint(x: hx, y: hy), options: [])
        ctx.restoreGState()
        // Bright head dot
        let cs2 = CGColorSpace(name: CGColorSpace.sRGB)!
        for (r, a, rr, gg, bb): (CGFloat,CGFloat,CGFloat,CGFloat,CGFloat) in [
            (glowW*2.2, alpha*0.12, 1.0, 0.60, 0.20),
            (glowW*1.2, alpha*0.30, 1.0, 0.80, 0.45),
            (glowW*0.6, alpha*0.80, 1.0, 0.95, 0.75),
            (glowW*0.3, alpha*1.00, 1.0, 1.00, 0.95),
        ] {
            ctx.saveGState()
            ctx.setFillColor(CGColor(colorSpace: cs2, components: [rr, gg, bb, a])!)
            ctx.fillEllipse(in: CGRect(x: hx-r, y: hy-r, width: r*2, height: r*2))
            ctx.restoreGState()
        }
    }

    // Main meteor — large diagonal, upper-right to lower-left
    meteor(hx: w*0.76, hy: h*0.20,  tx: w*0.14, ty: h*0.82,
           coreW: w*0.013, glowW: w*0.030, alpha: 1.0)

    // Secondary meteors — thinner, parallel
    meteor(hx: w*0.88, hy: h*0.12,  tx: w*0.52, ty: h*0.55,
           coreW: w*0.006, glowW: w*0.015, alpha: 0.65)
    meteor(hx: w*0.68, hy: h*0.08,  tx: w*0.42, ty: h*0.40,
           coreW: w*0.004, glowW: w*0.010, alpha: 0.45)
    meteor(hx: w*0.95, hy: h*0.32,  tx: w*0.72, ty: h*0.62,
           coreW: w*0.005, glowW: w*0.012, alpha: 0.40)

    // ── Coloured sparks — 8 game lane colours, spread along trail ────────────
    let sparks: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
        // x      y       r        R     G     B
        (0.58, 0.14, 0.014, 0.30, 1.00, 0.65),   // mint
        (0.84, 0.10, 0.011, 0.20, 0.80, 1.00),   // sky
        (0.45, 0.28, 0.012, 0.45, 0.55, 1.00),   // periwinkle
        (0.30, 0.44, 0.010, 0.72, 0.25, 1.00),   // purple
        (0.68, 0.26, 0.013, 1.00, 0.28, 0.65),   // pink
        (0.22, 0.60, 0.009, 1.00, 0.75, 0.20),   // gold
        (0.72, 0.38, 0.010, 1.00, 0.95, 0.35),   // yellow
        (0.90, 0.24, 0.008, 1.00, 1.00, 1.00),   // white
        (0.52, 0.46, 0.009, 0.30, 1.00, 0.65),   // mint small
        (0.80, 0.42, 0.007, 1.00, 0.28, 0.65),   // pink small
        (0.38, 0.62, 0.008, 0.20, 0.80, 1.00),   // sky small
    ]
    let cs3 = CGColorSpace(name: CGColorSpace.sRGB)!
    for (sx, sy, sr, rr, gg, bb) in sparks {
        let r = sr * w
        ctx.saveGState()
        ctx.setFillColor(CGColor(colorSpace: cs3, components: [rr, gg, bb, 0.20])!)
        ctx.fillEllipse(in: CGRect(x: sx*w-r*3, y: sy*h-r*3, width: r*6, height: r*6))
        ctx.restoreGState()
        ctx.saveGState()
        ctx.setFillColor(CGColor(colorSpace: cs3, components: [rr, gg, bb, 0.85])!)
        ctx.fillEllipse(in: CGRect(x: sx*w-r, y: sy*h-r, width: r*2, height: r*2))
        ctx.restoreGState()
    }
}

// ── PNG export ───────────────────────────────────────────────────────────────

func writePNG(name: String, px: Int) {
    let size = CGFloat(px)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(
        data: nil,
        width: px, height: px,
        bitsPerComponent: 8,
        bytesPerRow: px * 4,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        print("❌ failed to create context for \(name)")
        return
    }

    // CoreGraphics origin is bottom-left; flip to top-left for drawing
    ctx.translateBy(x: 0, y: size)
    ctx.scaleBy(x: 1, y: -1)

    drawIcon(in: ctx, size: size)

    guard let img = ctx.makeImage() else {
        print("❌ failed to make image for \(name)")
        return
    }

    let path = "\(outputDir)/\(name).png"
    let url  = URL(fileURLWithPath: path)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
        print("❌ failed to create destination for \(path)")
        return
    }
    CGImageDestinationAddImage(dest, img, nil)
    if CGImageDestinationFinalize(dest) {
        print("✅ \(path) (\(px)×\(px))")
    } else {
        print("❌ finalize failed for \(path)")
    }
}

for (name, px) in sizes {
    writePNG(name: name, px: px)
}
print("Done. Refresh Xcode's asset catalog to see the icons.")
