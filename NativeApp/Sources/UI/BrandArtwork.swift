import AppKit

/// Four-blade pinwheel, shared by the app icon and the template menu-bar icon.
enum BrandArtwork {
    static let accent = NSColor(srgbRed: 1.0, green: 0.36, blue: 0.0, alpha: 1)

    static func image(size: CGFloat, template: Bool = false) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let s = rect.width
            if !template {
                BrandArtwork.accent.setFill()
                NSBezierPath(roundedRect: rect.insetBy(dx: s * 0.04, dy: s * 0.04), xRadius: s * 0.22, yRadius: s * 0.22).fill()
            }
            (template ? NSColor.labelColor : NSColor.white).setFill()
            // The menu-bar mark has no tile around it, so it fills more of its square.
            let r = s * (template ? 0.42 : 0.31)
            for turn in 0..<4 {
                let blade = NSBezierPath()
                blade.move(to: NSPoint(x: r * 0.07, y: r * 0.07))
                blade.line(to: NSPoint(x: r * 0.07, y: r))
                blade.curve(to: NSPoint(x: r * 0.78, y: r * 0.42), controlPoint1: NSPoint(x: r * 0.52, y: r), controlPoint2: NSPoint(x: r * 0.78, y: r * 0.76))
                blade.close()
                var transform = AffineTransform(translationByX: rect.midX, byY: rect.midY)
                transform.rotate(byDegrees: CGFloat(turn) * -90)
                blade.transform(using: transform)
                blade.fill()
            }
            return true
        }
        image.isTemplate = template
        return image
    }
}
