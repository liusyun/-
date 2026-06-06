import Carbon
import Cocoa
import Foundation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private static let hotKeySignature: OSType = 0x4C505445
    private static let edgePeekWidth: CGFloat = 54
    private enum HotKeyID: UInt32 {
        case hide = 1
        case start = 2
        case area = 3
    }

    private var window: NSWindow?
    private var controller: PetViewController?
    private var lastVisibleFrame: NSRect?
    private var lastDragFrame: NSRect?
    private var lastDragSampleTime: TimeInterval?
    private var isAnimatingWindow = false
    private var dragSettleWorkItem: DispatchWorkItem?
    private var hideHotKey: EventHotKeyRef?
    private var startHotKey: EventHotKeyRef?
    private var areaHotKey: EventHotKeyRef?
    private var hotKeyHandler: EventHandlerRef?
    private var statusItem: NSStatusItem?
    private var settingsWindowController: SettingsWindowController?
    private var historyWindowController: HistoryWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        makeMenu()
        makeStatusItem()
        registerHotKeys()

        let controller = PetViewController()
        let window = NSWindow(
            contentRect: NSRect(x: 120, y: 300, width: 420, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = "学习桌宠"
        window.contentMinSize = NSSize(width: 360, height: 520)
        window.level = .statusBar
        configureSpaceBehavior(for: window)
        window.alphaValue = PetSettings.windowOpacity
        window.contentViewController = controller
        window.delegate = self
        window.isReleasedWhenClosed = false

        self.controller = controller
        self.window = window
        let initialFrame = defaultVisibleFrame(in: visibleFrame(for: window), for: window)
        lastVisibleFrame = initialFrame
        showWindowFromRightEdge(finalFrame: initialFrame, startAfterWake: false)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let hideHotKey {
            UnregisterEventHotKey(hideHotKey)
        }
        if let startHotKey {
            UnregisterEventHotKey(startHotKey)
        }
        if let areaHotKey {
            UnregisterEventHotKey(areaHotKey)
        }
        if let hotKeyHandler {
            RemoveEventHandler(hotKeyHandler)
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hideWindowAnimated()
        return false
    }

    func windowDidMove(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              window.isVisible,
              !isAnimatingWindow else {
            return
        }

        let now = ProcessInfo.processInfo.systemUptime
        let previousFrame = lastDragFrame ?? window.frame
        let previousTime = lastDragSampleTime ?? now
        let elapsed = max(now - previousTime, 1.0 / 120.0)
        let horizontalDelta = window.frame.minX - previousFrame.minX
        lastDragFrame = window.frame
        lastDragSampleTime = now
        lastVisibleFrame = window.frame

        if abs(horizontalDelta) > 0.2 {
            controller?.pushDragPhysics(horizontalDelta: horizontalDelta, elapsed: elapsed)
        }

        dragSettleWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.lastDragFrame = nil
            self?.lastDragSampleTime = nil
            self?.controller?.releaseDragPhysics()
        }
        dragSettleWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: workItem)
    }

    private func makeMenu() {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()

        appMenu.addItem(
            NSMenuItem(
                title: "退出学习桌宠",
                action: #selector(NSApplication.terminate(_:)),
                keyEquivalent: "q"
            )
        )

        appItem.submenu = appMenu
        menu.addItem(appItem)
        NSApp.mainMenu = menu
    }

    private func makeStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "宠"
        item.button?.toolTip = "学习桌宠"

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "显示桌宠", action: #selector(showPetFromMenu), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "隐藏桌宠", action: #selector(hidePetFromMenu), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "截图提问", action: #selector(startScreenshotFromMenu), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "框选截图提问", action: #selector(startAreaScreenshotFromMenu), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "停止生成", action: #selector(stopGenerationFromMenu), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "历史记录", action: #selector(openHistory), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "设置...", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出学习桌宠", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        for item in menu.items {
            item.target = self
        }

        item.menu = menu
        statusItem = item
    }

    @objc private func showPetFromMenu() {
        wakeWindowAnimated(startAfterWake: false)
    }

    @objc private func hidePetFromMenu() {
        hideWindowAnimated()
    }

    @objc private func startScreenshotFromMenu() {
        wakeWindowAnimated(startAfterWake: true)
    }

    @objc private func startAreaScreenshotFromMenu() {
        wakeWindowAnimated(startAfterWake: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.controller?.startAreaScreenshotQuestion()
        }
    }

    @objc private func stopGenerationFromMenu() {
        controller?.stopGeneration()
    }

    @objc private func openSettings() {
        if settingsWindowController == nil {
            let controller = SettingsWindowController(
                settings: PetSettings.current,
                models: self.controller?.availableModelNames ?? PetViewController.fallbackModels
            )
            controller.onSave = { [weak self] settings in
                self?.apply(settings)
            }
            settingsWindowController = controller
        } else {
            settingsWindowController?.update(settings: PetSettings.current, models: controller?.availableModelNames ?? PetViewController.fallbackModels)
        }

        settingsWindowController?.showWindow(nil)
        settingsWindowController?.window?.orderFrontRegardless()
    }

    @objc private func openHistory() {
        if historyWindowController == nil {
            historyWindowController = HistoryWindowController()
        }
        historyWindowController?.reload()
        historyWindowController?.showWindow(nil)
        historyWindowController?.window?.orderFrontRegardless()
    }

    private func apply(_ settings: PetSettings) {
        settings.save()
        controller?.apply(settings)
        if let window {
            window.alphaValue = settings.windowOpacity
            configureSpaceBehavior(for: window)
        }
    }

    private func registerHotKeys() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else {
                return noErr
            }

            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr, hotKeyID.signature == AppDelegate.hotKeySignature else {
                return noErr
            }

            let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                delegate.handleHotKey(hotKeyID.id)
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &hotKeyHandler
        )

        registerHotKey(
            keyCode: UInt32(kVK_ANSI_H),
            id: HotKeyID.hide.rawValue,
            output: &hideHotKey
        )
        registerHotKey(
            keyCode: UInt32(kVK_ANSI_S),
            id: HotKeyID.start.rawValue,
            output: &startHotKey
        )
        registerHotKey(
            keyCode: UInt32(kVK_ANSI_A),
            id: HotKeyID.area.rawValue,
            output: &areaHotKey
        )
    }

    private func registerHotKey(keyCode: UInt32, id: UInt32, output: inout EventHotKeyRef?) {
        let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: id)
        let status = RegisterEventHotKey(
            keyCode,
            UInt32(optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &output
        )

        if status != noErr {
            NSLog("Failed to register hot key \(id): \(status)")
        }
    }

    private func handleHotKey(_ id: UInt32) {
        switch HotKeyID(rawValue: id) {
        case .hide:
            hideWindowAnimated()
        case .start:
            wakeWindowAnimated(startAfterWake: true)
        case .area:
            wakeWindowAnimated(startAfterWake: false)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.controller?.startAreaScreenshotQuestion()
            }
        case nil:
            break
        }
    }

    private func status(_ message: String) {
        controller?.setStatus(message)
    }

    private func hideWindowAnimated() {
        guard let window else {
            return
        }

        guard window.isVisible else {
            status("已隐藏，按 Option+S 唤起并开始截图")
            return
        }

        guard !isAnimatingWindow else {
            return
        }

        isAnimatingWindow = true
        lastVisibleFrame = window.frame
        let screenFrame = visibleFrame(for: window)
        let currentFrame = window.frame
        let tuckedY = clampedY(currentFrame.minY, height: currentFrame.height, screenFrame: screenFrame)
        let tuckedFrame = NSRect(
            x: screenFrame.maxX - Self.edgePeekWidth,
            y: tuckedY,
            width: currentFrame.width,
            height: currentFrame.height
        )

        status("正在藏到屏幕边缘...")
        animateWindow(duration: 0.22, timing: .easeIn) {
            window.animator().setFrame(tuckedFrame, display: true)
            window.animator().alphaValue = 0.96
        } completion: { [weak self, weak window] in
            guard let self, let window else {
                return
            }

            window.orderOut(nil)
            window.alphaValue = 1
            self.isAnimatingWindow = false
            self.status("已隐藏，按 Option+S 唤起并开始截图")
        }
    }

    private func wakeWindowAnimated(startAfterWake: Bool) {
        guard let window else {
            return
        }

        guard !isAnimatingWindow else {
            return
        }

        if window.isVisible {
            window.orderOut(nil)
            window.alphaValue = 1
        }

        let screenFrame = activeVisibleFrame()
        let finalFrame = clampedFrame(lastVisibleFrame ?? defaultVisibleFrame(in: screenFrame, for: window), screenFrame: screenFrame)
        showWindowFromRightEdge(finalFrame: finalFrame, startAfterWake: startAfterWake)
    }

    private func showWindowFromRightEdge(finalFrame: NSRect, startAfterWake: Bool) {
        guard let window, !isAnimatingWindow else {
            return
        }

        isAnimatingWindow = true
        let screenFrame = activeVisibleFrame()
        let finalFrame = clampedFrame(finalFrame, screenFrame: screenFrame)
        let startFrame = NSRect(
            x: screenFrame.maxX - Self.edgePeekWidth,
            y: finalFrame.minY,
            width: finalFrame.width,
            height: finalFrame.height
        )

        window.setFrame(startFrame, display: false)
        window.alphaValue = 0.96
        configureSpaceBehavior(for: window)
        window.orderFrontRegardless()
        status("正在唤醒...")

        animateWindow(duration: 0.30, timing: .easeOut) {
            window.animator().setFrame(finalFrame, display: true)
            window.animator().alphaValue = 1
        } completion: { [weak self, weak window] in
            guard let self, let window else {
                return
            }

            window.alphaValue = 1
            self.lastVisibleFrame = finalFrame
            self.isAnimatingWindow = false
            self.status("已唤醒")
            if startAfterWake {
                self.controller?.startScreenshotQuestion()
            }
        }
    }

    private func animateWindow(
        duration: TimeInterval,
        timing: CAMediaTimingFunctionName,
        changes: @escaping @MainActor () -> Void,
        completion: (@MainActor () -> Void)? = nil
    ) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: timing)
            MainActor.assumeIsolated {
                changes()
            }
        } completionHandler: {
            guard let completion else {
                return
            }

            Task { @MainActor in
                completion()
            }
        }
    }

    private func configureSpaceBehavior(for window: NSWindow) {
        var behavior: NSWindow.CollectionBehavior = [.fullScreenAuxiliary, .ignoresCycle]
        if PetSettings.showOnAllSpaces {
            behavior.insert(.canJoinAllSpaces)
            behavior.insert(.stationary)
        }
        window.collectionBehavior = behavior
    }

    private func activeVisibleFrame() -> NSRect {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { screen in
            screen.frame.contains(mouseLocation)
        } ?? NSScreen.main

        return screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private func visibleFrame(for window: NSWindow) -> NSRect {
        window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private func defaultVisibleFrame(in screenFrame: NSRect, for window: NSWindow) -> NSRect {
        NSRect(
            x: screenFrame.maxX - window.frame.width - 24,
            y: screenFrame.midY - window.frame.height / 2,
            width: window.frame.width,
            height: window.frame.height
        )
    }

    private func clampedFrame(_ frame: NSRect, screenFrame: NSRect) -> NSRect {
        let x = min(max(frame.minX, screenFrame.minX + 16), screenFrame.maxX - frame.width - 16)
        let y = clampedY(frame.minY, height: frame.height, screenFrame: screenFrame)
        return NSRect(x: x, y: y, width: frame.width, height: frame.height)
    }

    private func clampedY(_ y: CGFloat, height: CGFloat, screenFrame: NSRect) -> CGFloat {
        min(max(y, screenFrame.minY + 16), screenFrame.maxY - height - 16)
    }
}

