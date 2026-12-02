import AppKit

/// The menu bar icon: a small rocket taking off (Apple's symbols have no rocket). Drawn as a template,
/// so the Mac colours it for day and night like every other menu bar icon.
enum RocketIcon {
    /// A four-pointed star: long thin rays with a waist, like a twinkle.
    private static func star(at c: NSPoint, radius r: CGFloat) {
        let w = r * 0.28
        let p = NSBezierPath()
        p.move(to: NSPoint(x: c.x, y: c.y + r))
        p.line(to: NSPoint(x: c.x + w, y: c.y + w))
        p.line(to: NSPoint(x: c.x + r, y: c.y))
        p.line(to: NSPoint(x: c.x + w, y: c.y - w))
        p.line(to: NSPoint(x: c.x, y: c.y - r))
        p.line(to: NSPoint(x: c.x - w, y: c.y - w))
        p.line(to: NSPoint(x: c.x - r, y: c.y))
        p.line(to: NSPoint(x: c.x - w, y: c.y + w))
        p.close()
        p.fill()
    }

    static func image(size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            guard let g = NSGraphicsContext.current?.cgContext else { return false }
            let s = rect.width / 18
            g.scaleBy(x: s, y: s)
            NSColor.black.setFill()
            // Two small four-pointed stars in the free corners (upper left, lower right).
            star(at: NSPoint(x: 3.6, y: 14.6), radius: 2.1)
            star(at: NSPoint(x: 15.0, y: 3.4), radius: 1.5)
            g.saveGState()
            defer { g.restoreGState() }
            // Lean the rocket 45° to the upper right, around the middle of the box.
            g.translateBy(x: 9.6, y: 9.4)
            g.rotate(by: -.pi / 4)
            g.translateBy(x: -9, y: -9)
            NSColor.black.setStroke()
            NSColor.black.setFill()

            // Body: a pointed nose, round shoulders, a flat tail.
            let body = NSBezierPath()
            body.move(to: NSPoint(x: 9, y: 17.2))
            body.curve(to: NSPoint(x: 11.7, y: 10.4), controlPoint1: NSPoint(x: 10.9, y: 15.6), controlPoint2: NSPoint(x: 11.7, y: 13.2))
            body.line(to: NSPoint(x: 11.3, y: 6.6))
            body.line(to: NSPoint(x: 6.7, y: 6.6))
            body.line(to: NSPoint(x: 6.3, y: 10.4))
            body.curve(to: NSPoint(x: 9, y: 17.2), controlPoint1: NSPoint(x: 6.3, y: 13.2), controlPoint2: NSPoint(x: 7.1, y: 15.6))
            body.close()
            body.lineWidth = 1.5
            body.lineJoinStyle = .round
            body.stroke()

            // Window.
            NSBezierPath(ovalIn: NSRect(x: 7.75, y: 10.75, width: 2.5, height: 2.5)).fill()

            // Fins.
            for side in [-1.0, 1.0] {
                let fin = NSBezierPath()
                fin.move(to: NSPoint(x: 9 + side * 2.5, y: 9.6))
                fin.line(to: NSPoint(x: 9 + side * 4.4, y: 6.6))
                fin.line(to: NSPoint(x: 9 + side * 4.4, y: 5.4))
                fin.line(to: NSPoint(x: 9 + side * 2.3, y: 6.6))
                fin.close()
                fin.fill()
            }

            // Flame: taking off.
            let flame = NSBezierPath()
            flame.move(to: NSPoint(x: 7.6, y: 5.6))
            flame.curve(to: NSPoint(x: 9, y: 1.0), controlPoint1: NSPoint(x: 7.6, y: 3.8), controlPoint2: NSPoint(x: 8.4, y: 2.4))
            flame.curve(to: NSPoint(x: 10.4, y: 5.6), controlPoint1: NSPoint(x: 9.6, y: 2.4), controlPoint2: NSPoint(x: 10.4, y: 3.8))
            flame.close()
            flame.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "AMS Launch Mate"
        return image
    }
}
