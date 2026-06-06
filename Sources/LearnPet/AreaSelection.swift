import Carbon
import Cocoa

@MainActor
final class AreaSelectionController {
    private static var activeWindow: AreaSelectionWindow?

    static func select(completion: @escaping (NSRect?) -> Void) {
        cancelActive()

        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouseLocation) } ?? NSScreen.main
        guard let screen else {
            completion(nil)
            return
        }

        let view = AreaSelectionView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.completion = { rect in
            activeWindow?.orderOut(nil)
            activeWindow?.contentView = nil
            activeWindow = nil
            completion(rect)
        }

        let window = AreaSelectionWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.acceptsMouseMovedEvents = true
        window.contentView = view
        window.initialFirstResponder = view
        activeWindow = window
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
    }

    static func cancelActive() {
        activeWindow?.orderOut(nil)
        activeWindow?.contentView = nil
        activeWindow = nil
    }
}

final class AreaSelectionWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        AreaSelectionController.cancelActive()
    }
}

final class AreaSelectionView: NSView {
    var completion: ((NSRect?) -> Void)?
    private var startPoint: NSPoint?
    private var currentPoint: NSPoint?
    private var didFinish = false

    override var acceptsFirstResponder: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.26).setFill()
        bounds.fill()

        guard let selectionRect else {
            return
        }

        NSColor.clear.setFill()
        selectionRect.fill(using: .clear)
        NSColor.systemBlue.setStroke()
        let path = NSBezierPath(rect: selectionRect)
        path.lineWidth = 2
        path.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        startPoint = convert(event.locationInWindow, from: nil)
        currentPoint = startPoint
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        currentPoint = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        currentPoint = convert(event.locationInWindow, from: nil)
        guard let rect = selectionRect, rect.width > 12, rect.height > 12 else {
            finish(nil)
            return
        }

        let originInScreen = convert(rect.origin, to: nil)
        let screenRect = NSRect(
            x: (window?.frame.minX ?? 0) + originInScreen.x,
            y: (window?.frame.minY ?? 0) + originInScreen.y,
            width: rect.width,
            height: rect.height
        )
        finish(screenRect)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Escape) {
            finish(nil)
        } else {
            super.keyDown(with: event)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        finish(nil)
    }

    private func finish(_ rect: NSRect?) {
        guard !didFinish else {
            return
        }

        didFinish = true
        completion?(rect)
    }

    private var selectionRect: NSRect? {
        guard let startPoint, let currentPoint else {
            return nil
        }

        return NSRect(
            x: min(startPoint.x, currentPoint.x),
            y: min(startPoint.y, currentPoint.y),
            width: abs(startPoint.x - currentPoint.x),
            height: abs(startPoint.y - currentPoint.y)
        )
    }
}

