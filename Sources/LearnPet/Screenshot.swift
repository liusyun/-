import Cocoa
import CoreGraphics
import Foundation

enum Screenshot {
    static func captureMainDisplayJPEG() -> Data? {
        if !CGPreflightScreenCaptureAccess() {
            _ = CGRequestScreenCaptureAccess()
        }

        guard let image = CGDisplayCreateImage(CGMainDisplayID()) else {
            return nil
        }

        let bitmap = NSBitmapImageRep(cgImage: image)
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.68])
    }

    static func capture(rect: NSRect) -> Data? {
        if !CGPreflightScreenCaptureAccess() {
            _ = CGRequestScreenCaptureAccess()
        }

        let displayHeight = CGFloat(CGDisplayPixelsHigh(CGMainDisplayID()))
        let captureRect = CGRect(
            x: rect.minX,
            y: displayHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )

        guard let image = CGWindowListCreateImage(captureRect, .optionOnScreenOnly, kCGNullWindowID, [.bestResolution]) else {
            return nil
        }

        let bitmap = NSBitmapImageRep(cgImage: image)
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.74])
    }
}

