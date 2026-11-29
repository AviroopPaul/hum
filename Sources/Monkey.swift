import AppKit

/// Hum's logo: a monkey wearing headphones. One drawing used for the app icon,
/// the menu bar glyph and the no-artwork placeholder.
/// Coordinates are in a 1024 x 1024 design space, y pointing up.
enum Monkey {
    private static func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255,
                blue: CGFloat(h & 0xFF) / 255, alpha: a)
    }

    private static func gradient(_ a: UInt32, _ b: UInt32) -> CGGradient {
        CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                   colors: [rgb(a), rgb(b)] as CFArray, locations: [0, 1])!
    }

    private static func fill(_ ctx: CGContext, _ path: CGPath, _ top: UInt32, _ bottom: UInt32) {
        let box = path.boundingBox
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.drawLinearGradient(gradient(top, bottom), start: CGPoint(x: box.midX, y: box.maxY),
                               end: CGPoint(x: box.midX, y: box.minY), options: [])
        ctx.restoreGState()
    }

    private static func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil)
    }

    private static func ellipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h), transform: nil)
    }

    private static func cup(_ cx: CGFloat) -> CGPath {
        CGPath(roundedRect: CGRect(x: cx - 62, y: 352, width: 124, height: 216),
               cornerWidth: 56, cornerHeight: 56, transform: nil)
    }

    // MARK: Full colour

    /// Draws the monkey into `rect`. With `tile`, it sits on the dark rounded-square app tile.
    static func draw(in ctx: CGContext, rect: CGRect, tile: Bool) {
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.minY)
        ctx.scaleBy(x: rect.width / 1024, y: rect.height / 1024)

        if tile {
            let body = CGRect(x: 100, y: 100, width: 824, height: 824)
            let shape = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 34, color: rgb(0x000000, 0.35))
            ctx.addPath(shape); ctx.setFillColor(rgb(0x1B1E28)); ctx.fillPath()
            ctx.restoreGState()
            fill(ctx, shape, 0x2E3446, 0x161922)
            ctx.saveGState()
            ctx.addPath(shape); ctx.clip()
            ctx.drawRadialGradient(
                CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [rgb(0xF2A65A, 0.20), rgb(0xF2A65A, 0)] as CFArray, locations: [0, 1])!,
                startCenter: CGPoint(x: 512, y: 470), startRadius: 0,
                endCenter: CGPoint(x: 512, y: 470), endRadius: 400, options: [])
            ctx.restoreGState()
            // Shrink the monkey a little so it breathes inside the tile.
            ctx.translateBy(x: 512, y: 500); ctx.scaleBy(x: 0.86, y: 0.86); ctx.translateBy(x: -512, y: -500)
        }

        // Headband (behind the head).
        let band = CGMutablePath()
        band.addArc(center: CGPoint(x: 512, y: 470), radius: 282, startAngle: .pi * 20 / 180,
                    endAngle: .pi * 160 / 180, clockwise: false)
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineWidth(52)
        ctx.addPath(band); ctx.setStrokeColor(rgb(0xC9573F)); ctx.strokePath()
        ctx.setLineWidth(30)
        ctx.addPath(band); ctx.setStrokeColor(rgb(0xF08A5D)); ctx.strokePath()
        ctx.restoreGState()

        // Head.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: rgb(0x000000, 0.30))
        ctx.addPath(circle(512, 470, 248)); ctx.setFillColor(rgb(0x6E4426)); ctx.fillPath()
        ctx.restoreGState()
        fill(ctx, circle(512, 470, 248), 0x8A5A34, 0x5C371D)

        // Tuft of hair peeking under the band.
        let tuft = CGMutablePath()
        tuft.move(to: CGPoint(x: 470, y: 700))
        tuft.addQuadCurve(to: CGPoint(x: 520, y: 770), control: CGPoint(x: 470, y: 760))
        tuft.addQuadCurve(to: CGPoint(x: 560, y: 700), control: CGPoint(x: 540, y: 730))
        tuft.closeSubpath()
        ctx.addPath(tuft); ctx.setFillColor(rgb(0x7E5130)); ctx.fillPath()

        // Face: two eye lobes plus a wide muzzle.
        let face = CGMutablePath()
        face.addPath(circle(436, 500, 104))
        face.addPath(circle(588, 500, 104))
        face.addPath(ellipse(512, 382, 344, 236))
        fill(ctx, face, 0xF1D3AE, 0xDDB088)

        // Eyes with highlights.
        for x in [CGFloat(440), 584] {
            ctx.addPath(ellipse(x, 510, 50, 64)); ctx.setFillColor(rgb(0x2A1B12)); ctx.fillPath()
            ctx.addPath(circle(x + 11, 525, 11)); ctx.setFillColor(rgb(0xFFFFFF, 0.95)); ctx.fillPath()
        }

        // Cheeks.
        for x in [CGFloat(388), 636] {
            ctx.addPath(ellipse(x, 420, 66, 34)); ctx.setFillColor(rgb(0xE9866B, 0.35)); ctx.fillPath()
        }

        // Nostrils and smile.
        for x in [CGFloat(494), 530] {
            ctx.addPath(ellipse(x, 420, 18, 13)); ctx.setFillColor(rgb(0x5A3420)); ctx.fillPath()
        }
        let smile = CGMutablePath()
        smile.move(to: CGPoint(x: 446, y: 372))
        smile.addQuadCurve(to: CGPoint(x: 578, y: 372), control: CGPoint(x: 512, y: 318))
        ctx.saveGState()
        ctx.setLineCap(.round); ctx.setLineWidth(13)
        ctx.addPath(smile); ctx.setStrokeColor(rgb(0x5A3420)); ctx.strokePath()
        ctx.restoreGState()

        // Ear cups over the ears, with a soft pad on the inside edge.
        for cx in [CGFloat(256), 768] {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: rgb(0x000000, 0.35))
            ctx.addPath(cup(cx)); ctx.setFillColor(rgb(0xD9634A)); ctx.fillPath()
            ctx.restoreGState()
            fill(ctx, cup(cx), 0xF6B862, 0xE5684F)
            let padX = cx < 512 ? cx + 40 : cx - 40
            let pad = CGPath(roundedRect: CGRect(x: padX - 16, y: 376, width: 32, height: 168),
                             cornerWidth: 16, cornerHeight: 16, transform: nil)
            ctx.addPath(pad); ctx.setFillColor(rgb(0x3A2418, 0.55)); ctx.fillPath()
            let shine = CGPath(roundedRect: CGRect(x: cx - 30, y: 500, width: 22, height: 50),
                               cornerWidth: 11, cornerHeight: 11, transform: nil)
            ctx.addPath(shine); ctx.setFillColor(rgb(0xFFFFFF, 0.28)); ctx.fillPath()
        }

        ctx.restoreGState()
    }

    static func image(size: CGFloat, tile: Bool) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { r in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            draw(in: ctx, rect: r, tile: tile)
            return true
        }
    }

    // MARK: Menu bar template

    /// Monochrome silhouette for the menu bar. Eyes open while playing, closed when paused.
    static func template(playing: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 16), flipped: false) { r in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cx = r.midX, cy: CGFloat = 7.2
            ctx.setFillColor(.black)
            ctx.setStrokeColor(.black)

            // Band.
            ctx.setLineWidth(1.5)
            ctx.setLineCap(.round)
            ctx.addArc(center: CGPoint(x: cx, y: cy), radius: 6.9, startAngle: .pi * 22 / 180,
                       endAngle: .pi * 158 / 180, clockwise: false)
            ctx.strokePath()

            // Head.
            ctx.addEllipse(in: CGRect(x: cx - 5.4, y: cy - 5.6, width: 10.8, height: 10.8))
            ctx.fillPath()

            // Cups.
            for x in [cx - 6.6, cx + 6.6] {
                ctx.addPath(CGPath(roundedRect: CGRect(x: x - 1.5, y: cy - 3.4, width: 3, height: 5.6),
                                   cornerWidth: 1.4, cornerHeight: 1.4, transform: nil))
                ctx.fillPath()
            }

            // Cut the monkey's face mask out of the head: two eye lobes and a muzzle.
            ctx.setBlendMode(.clear)
            ctx.addEllipse(in: CGRect(x: cx - 3.9, y: cy - 1.4, width: 4.0, height: 4.2))
            ctx.addEllipse(in: CGRect(x: cx - 0.1, y: cy - 1.4, width: 4.0, height: 4.2))
            ctx.addEllipse(in: CGRect(x: cx - 3.3, y: cy - 4.0, width: 6.6, height: 4.0))
            ctx.fillPath()

            // Features back in solid.
            ctx.setBlendMode(.normal)
            for x in [cx - 1.85, cx + 1.85] {
                if playing {
                    ctx.addEllipse(in: CGRect(x: x - 0.8, y: cy + 0.05, width: 1.6, height: 1.9))
                } else {
                    ctx.addPath(CGPath(roundedRect: CGRect(x: x - 1.0, y: cy + 0.55, width: 2.0, height: 0.75),
                                       cornerWidth: 0.37, cornerHeight: 0.37, transform: nil))
                }
                ctx.fillPath()
            }
            ctx.setLineWidth(0.75)
            ctx.move(to: CGPoint(x: cx - 1.3, y: cy - 2.5))
            ctx.addQuadCurve(to: CGPoint(x: cx + 1.3, y: cy - 2.5), control: CGPoint(x: cx, y: cy - 3.4))
            ctx.strokePath()
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = "Hum"
        return img
    }

    /// Debug/tooling: write PNGs of the icon (1024) and menu glyphs (18x16 @8x) and exit.
    static func renderAssets(to dir: String) {
        func png(_ draw: (CGContext, CGRect) -> Void, _ w: Int, _ h: Int, _ name: String) {
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                       samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                       colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            draw(NSGraphicsContext.current!.cgContext, CGRect(x: 0, y: 0, width: w, height: h))
            NSGraphicsContext.restoreGraphicsState()
            try? rep.representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: dir).appendingPathComponent(name))
        }
        png({ ctx, r in draw(in: ctx, rect: r, tile: true) }, 1024, 1024, "icon-1024.png")
        for (playing, name) in [(true, "menubar-playing.png"), (false, "menubar-paused.png")] {
            png({ ctx, r in
                ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(r)
                ctx.scaleBy(x: 8, y: 8)
                template(playing: playing).draw(in: NSRect(x: 0, y: 0, width: 18, height: 16))
            }, 144, 128, name)
        }
    }
}
