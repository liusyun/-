import Cocoa

enum PetTheme: String, CaseIterable {
    case mint
    case berry
    case sun
    case ocean

    var title: String {
        switch self {
        case .mint: return "薄荷"
        case .berry: return "莓果"
        case .sun: return "暖阳"
        case .ocean: return "海蓝"
        }
    }

    var bodyColor: NSColor {
        switch self {
        case .mint: return NSColor(calibratedRed: 0.13, green: 0.62, blue: 0.55, alpha: 1)
        case .berry: return NSColor(calibratedRed: 0.78, green: 0.26, blue: 0.48, alpha: 1)
        case .sun: return NSColor(calibratedRed: 0.94, green: 0.58, blue: 0.17, alpha: 1)
        case .ocean: return NSColor(calibratedRed: 0.18, green: 0.43, blue: 0.78, alpha: 1)
        }
    }
}

final class PetFaceView: NSView {
    var theme: PetTheme = .mint {
        didSet {
            needsDisplay = true
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        startBreathing()
    }

    private func startBreathing() {
        wantsLayer = true
        let animation = CABasicAnimation(keyPath: "transform.scale")
        animation.fromValue = 0.992
        animation.toValue = 1.018
        animation.duration = 1.6
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer?.add(animation, forKey: "pet-breathing")
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let bounds = bounds.insetBy(dx: 42, dy: 8)
        theme.bodyColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 28, yRadius: 28).fill()

        NSColor(calibratedRed: 0.04, green: 0.20, blue: 0.20, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: bounds.minX + 54, y: bounds.midY + 8, width: 16, height: 20)).fill()
        NSBezierPath(ovalIn: NSRect(x: bounds.maxX - 70, y: bounds.midY + 8, width: 16, height: 20)).fill()

        NSColor.white.withAlphaComponent(0.9).setStroke()
        let smile = NSBezierPath()
        smile.lineWidth = 4
        smile.move(to: NSPoint(x: bounds.midX - 28, y: bounds.midY - 16))
        smile.curve(
            to: NSPoint(x: bounds.midX + 28, y: bounds.midY - 16),
            controlPoint1: NSPoint(x: bounds.midX - 14, y: bounds.midY - 36),
            controlPoint2: NSPoint(x: bounds.midX + 14, y: bounds.midY - 36)
        )
        smile.stroke()

        NSColor(calibratedRed: 0.95, green: 0.72, blue: 0.18, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: bounds.midX - 8, y: bounds.maxY - 4, width: 16, height: 16)).fill()
    }
}

