import UIKit

enum ProceduralTextures {
    static func windowGridTexture(
        cols: Int,
        rows: Int,
        baseColor: UIColor,
        litColors: [UIColor],
        litChance: Double = 0.7,
        seed: Int = 11
    ) -> UIImage {
        let size = CGSize(width: 256, height: 256)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            baseColor.setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            var s = seed * 9301 + 49297
            func nextRand() -> Double {
                s = (s * 9301 + 49297) % 233280
                return Double(s) / 233280.0
            }

            let pad: CGFloat = 14
            let cellW = (size.width - pad * 2) / CGFloat(cols)
            let cellH = (size.height - pad * 2) / CGFloat(rows)

            for r in 0..<rows {
                for c in 0..<cols {
                    let rect = CGRect(
                        x: pad + CGFloat(c) * cellW + cellW * 0.16,
                        y: pad + CGFloat(r) * cellH + cellH * 0.16,
                        width: cellW * 0.68,
                        height: cellH * 0.68
                    )
                    if nextRand() < litChance, !litColors.isEmpty {
                        let pick = litColors[Int(nextRand() * Double(litColors.count)) % litColors.count]
                        cg.saveGState()
                        cg.setShadow(offset: .zero, blur: 7, color: pick.cgColor)
                        pick.setFill()
                        cg.fill(rect)
                        cg.restoreGState()
                    } else {
                        UIColor(red: 0.09, green: 0.11, blue: 0.17, alpha: 1.0).setFill()
                        cg.fill(rect)
                    }
                }
            }
        }
    }

    static func neonSignTexture(
        text: String,
        background: UIColor,
        glowColor: UIColor,
        vertical: Bool
    ) -> UIImage {
        let size = vertical ? CGSize(width: 96, height: 256) : CGSize(width: 256, height: 96)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            background.setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            cg.saveGState()
            cg.setShadow(offset: .zero, blur: 10, color: glowColor.cgColor)
            glowColor.setStroke()
            cg.setLineWidth(6)
            cg.stroke(CGRect(x: 8, y: 8, width: size.width - 16, height: size.height - 16))
            cg.restoreGState()

            let style = NSMutableParagraphStyle()
            style.alignment = .center
            let shadow = NSShadow()
            shadow.shadowColor = glowColor
            shadow.shadowBlurRadius = 10

            let font = UIFont.boldSystemFont(ofSize: vertical ? 36 : 40)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.white,
                .paragraphStyle: style,
                .shadow: shadow
            ]

            if vertical {
                let chars = Array(text)
                let step = (size.height - 32) / CGFloat(max(chars.count, 1))
                for (index, ch) in chars.enumerated() {
                    let s = String(ch) as NSString
                    let rect = CGRect(x: 0, y: 16 + step * CGFloat(index) + (step - 42) * 0.5, width: size.width, height: 44)
                    s.draw(in: rect, withAttributes: attrs)
                }
            } else {
                let s = text as NSString
                let rect = CGRect(x: 0, y: (size.height - 48) * 0.5, width: size.width, height: 48)
                s.draw(in: rect, withAttributes: attrs)
            }
        }
    }

    static func tokyoRoadTexture() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext

            // Sidewalks
            UIColor(red: 0.18, green: 0.19, blue: 0.26, alpha: 1.0).setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // Tile grid lines
            UIColor(white: 1.0, alpha: 0.05).setStroke()
            cg.setLineWidth(2)
            for i in stride(from: 0, through: 512, by: 32) {
                cg.move(to: CGPoint(x: i, y: 0)); cg.addLine(to: CGPoint(x: i, y: 512))
                cg.move(to: CGPoint(x: 0, y: i)); cg.addLine(to: CGPoint(x: 512, y: i))
            }
            cg.strokePath()

            // Wet asphalt crossing roads
            UIColor(red: 0.098, green: 0.11, blue: 0.15, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 0, y: 290, width: 512, height: 165))
            cg.fill(CGRect(x: 285, y: 0, width: 165, height: 512))

            // Curbs
            UIColor(red: 0.28, green: 0.30, blue: 0.38, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 0, y: 282, width: 285, height: 10))
            cg.fill(CGRect(x: 277, y: 0, width: 10, height: 290))
            cg.fill(CGRect(x: 450, y: 0, width: 10, height: 290))
            cg.fill(CGRect(x: 0, y: 455, width: 285, height: 10))

            // Zebra crosswalk stripes
            UIColor(red: 0.87, green: 0.90, blue: 0.95, alpha: 1.0).setFill()
            for i in 0..<6 {
                cg.fill(CGRect(x: 195, y: 305 + i * 24, width: 68, height: 12))
                cg.fill(CGRect(x: 300 + i * 24, y: 195, width: 12, height: 68))
            }

            // Amber lane dashes
            UIColor(red: 0.90, green: 0.66, blue: 0.24, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 365, y: 20, width: 6, height: 48))
            cg.fill(CGRect(x: 365, y: 95, width: 6, height: 48))
            cg.fill(CGRect(x: 20, y: 370, width: 48, height: 6))
            cg.fill(CGRect(x: 95, y: 370, width: 48, height: 6))
        }
    }

    static func lighthouseStripeTexture() -> UIImage {
        let size = CGSize(width: 128, height: 256)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let bands = 6
            let bandH = size.height / CGFloat(bands)
            for i in 0..<bands {
                let col = i % 2 == 0
                    ? UIColor(red: 0.85, green: 0.24, blue: 0.24, alpha: 1.0)
                    : UIColor(red: 0.96, green: 0.95, blue: 0.92, alpha: 1.0)
                col.setFill()
                cg.fill(CGRect(x: 0, y: CGFloat(i) * bandH, width: size.width, height: bandH + 1))
            }
        }
    }

    static func beamGradientTexture() -> UIImage {
        let size = CGSize(width: 64, height: 256)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor(red: 1.0, green: 0.97, blue: 0.82, alpha: 0.82).cgColor,
                UIColor(red: 1.0, green: 0.94, blue: 0.72, alpha: 0.30).cgColor,
                UIColor(red: 0.85, green: 0.92, blue: 1.0, alpha: 0.05).cgColor,
                UIColor(red: 0.80, green: 0.88, blue: 1.0, alpha: 0.0).cgColor
            ] as CFArray
            let locations: [CGFloat] = [0.0, 0.36, 0.78, 1.0]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
                cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
            }
        }
    }

    static func radialGlowTexture(color: UIColor) -> UIImage {
        let size = CGSize(width: 128, height: 128)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [
                color.withAlphaComponent(0.95).cgColor,
                color.withAlphaComponent(0.42).cgColor,
                color.withAlphaComponent(0.0).cgColor
            ] as CFArray
            let locations: [CGFloat] = [0.0, 0.38, 1.0]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
                let center = CGPoint(x: 64, y: 64)
                cg.drawRadialGradient(gradient, startCenter: center, startRadius: 2, endCenter: center, endRadius: 62, options: [])
            }
        }
    }

    static func softParticleDot(color: UIColor = .white) -> UIImage {
        let size = CGSize(width: 24, height: 24)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [
                color.withAlphaComponent(1.0).cgColor,
                color.withAlphaComponent(0.92).cgColor,
                color.withAlphaComponent(0.0).cgColor
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.45, 1.0]) {
                let c = CGPoint(x: 12, y: 12)
                cg.drawRadialGradient(gradient, startCenter: c, startRadius: 1, endCenter: c, endRadius: 11, options: [])
            }
        }
    }

    static func rainStreakTexture() -> UIImage {
        let size = CGSize(width: 6, height: 72)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor(red: 0.78, green: 0.90, blue: 1.0, alpha: 0.0).cgColor,
                UIColor(red: 0.84, green: 0.94, blue: 1.0, alpha: 0.85).cgColor,
                UIColor(red: 0.92, green: 0.97, blue: 1.0, alpha: 0.0).cgColor
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.50, 1.0]) {
                cg.drawLinearGradient(gradient, start: CGPoint(x: 3, y: 0), end: CGPoint(x: 3, y: 72), options: [])
            }
        }
    }

    static func londonClockFaceTexture() -> UIImage {
        let size = CGSize(width: 128, height: 128)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            UIColor(red: 0.35, green: 0.27, blue: 0.16, alpha: 1.0).setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // Warm glowing ivory clock dial
            UIColor(red: 1.0, green: 0.94, blue: 0.74, alpha: 1.0).setFill()
            cg.fillEllipse(in: CGRect(x: 12, y: 12, width: 104, height: 104))

            // Ornate brass border
            UIColor(red: 0.75, green: 0.56, blue: 0.22, alpha: 1.0).setStroke()
            cg.setLineWidth(6)
            cg.strokeEllipse(in: CGRect(x: 12, y: 12, width: 104, height: 104))

            // 12 hour ticks
            UIColor(red: 0.14, green: 0.12, blue: 0.10, alpha: 1.0).setStroke()
            cg.setLineWidth(3)
            let c = CGPoint(x: 64, y: 64)
            for i in 0..<12 {
                let ang = CGFloat(i) * (.pi / 6.0)
                let p1 = CGPoint(x: c.x + cos(ang) * 38, y: c.y + sin(ang) * 38)
                let p2 = CGPoint(x: c.x + cos(ang) * 46, y: c.y + sin(ang) * 46)
                cg.move(to: p1); cg.addLine(to: p2)
            }
            cg.strokePath()

            // Classic clock hands (10:10)
            cg.setLineWidth(5)
            cg.setLineCap(.round)
            cg.move(to: c); cg.addLine(to: CGPoint(x: 44, y: 46))
            cg.move(to: c); cg.addLine(to: CGPoint(x: 88, y: 44))
            cg.strokePath()
        }
    }

    static func londonCobbleRoadTexture() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            // Wet London stone pavement
            UIColor(red: 0.23, green: 0.25, blue: 0.30, alpha: 1.0).setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // Cobblestone grid hint
            UIColor(white: 1.0, alpha: 0.05).setStroke()
            cg.setLineWidth(2)
            for y in stride(from: 0, through: 512, by: 24) {
                cg.move(to: CGPoint(x: 0, y: y)); cg.addLine(to: CGPoint(x: 512, y: y))
            }
            cg.strokePath()

            // Westminster avenue
            UIColor(red: 0.13, green: 0.14, blue: 0.18, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 0, y: 265, width: 512, height: 120))

            // White dashed road markings
            UIColor(white: 0.9, alpha: 0.78).setFill()
            for x in stride(from: 24, to: 480, by: 68) {
                cg.fill(CGRect(x: x, y: 322, width: 38, height: 5))
            }

            // River Thames strip along front edge
            UIColor(red: 0.10, green: 0.24, blue: 0.34, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 0, y: 405, width: 512, height: 107))

            // Stone embankment wall edge
            UIColor(red: 0.45, green: 0.44, blue: 0.42, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 0, y: 392, width: 512, height: 15))
        }
    }

    static func arabiaSandTexture() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            // Warm golden Arabian desert sand gradient
            let colors = [
                UIColor(red: 0.87, green: 0.69, blue: 0.44, alpha: 1.0).cgColor,
                UIColor(red: 0.78, green: 0.56, blue: 0.33, alpha: 1.0).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 512, y: 512), options: [])
            }

            // Soft sculpted wind-swept sand ripple lines
            UIColor(red: 0.95, green: 0.82, blue: 0.58, alpha: 0.28).setStroke()
            cg.setLineWidth(5)
            for row in 0..<10 {
                let yBase = CGFloat(row) * 54 + 20
                cg.move(to: CGPoint(x: 0, y: yBase))
                cg.addCurve(
                    to: CGPoint(x: 512, y: yBase + 14),
                    control1: CGPoint(x: 170, y: yBase - 22),
                    control2: CGPoint(x: 340, y: yBase + 32)
                )
            }
            cg.strokePath()

            // Geometric sandstone courtyard mosaic plaza around center-left
            UIColor(red: 0.83, green: 0.73, blue: 0.58, alpha: 0.88).setFill()
            cg.fill(CGRect(x: 32, y: 240, width: 225, height: 220))
            UIColor(red: 0.62, green: 0.48, blue: 0.32, alpha: 0.45).setStroke()
            cg.setLineWidth(3)
            cg.stroke(CGRect(x: 42, y: 250, width: 205, height: 200))
        }
    }

    static func nyAvenueRoadTexture() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            // Concrete Manhattan sidewalk
            UIColor(red: 0.30, green: 0.32, blue: 0.37, alpha: 1.0).setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // Midtown Avenue asphalt
            UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 0, y: 270, width: 512, height: 175))

            // Iconic Manhattan double yellow center line
            UIColor(red: 0.96, green: 0.76, blue: 0.18, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 0, y: 350, width: 512, height: 5))
            cg.fill(CGRect(x: 0, y: 360, width: 512, height: 5))

            // White avenue crosswalk
            UIColor(white: 0.92, alpha: 0.88).setFill()
            for i in 0..<6 {
                cg.fill(CGRect(x: 315, y: 282 + i * 26, width: 72, height: 13))
            }
        }
    }
}
