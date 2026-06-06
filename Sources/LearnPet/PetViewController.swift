import Cocoa
import Foundation

final class PetViewController: NSViewController {
    static let fallbackModels = [
        "qwen/qwen3-coder-30b",
        "qwen/qwen3.6-30b-a3b",
        "google/gemma-4-31b"
    ]

    private let defaultQuestion = "请看一下当前屏幕，告诉我现在应该学习什么、下一步怎么操作。"
    private let serverField = NSTextField(string: PetSettings.current.serverURL)
    private let modelMenu = NSPopUpButton()
    private let tokenField = NSSecureTextField(string: PetSettings.current.apiToken)
    private let questionField = NSTextField(string: "")
    private let petView = PetFaceView()
    private let answerView = NSTextView()
    private let statusLabel = NSTextField(labelWithString: "准备就绪")
    private let askButton = NSButton(title: "文字提问", target: nil, action: nil)
    private let screenButton = NSButton(title: "截图提问", target: nil, action: nil)
    private let testButton = NSButton(title: "检测模型", target: nil, action: nil)
    private let stopButton = NSButton(title: "停止", target: nil, action: nil)
    private let speechSynthesizer = NSSpeechSynthesizer()
    private var currentQuestionForHistory = ""
    private var currentModeForHistory = ""
    private var activeChat: ChatStreamRequest?
    private var dragPhysicsTimer: Timer?
    private var dragOffset: CGFloat = 0
    private var dragVelocity: CGFloat = 0
    private var dragTargetOffset: CGFloat = 0
    private var dragIsReturning = false

    override func loadView() {
        view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        populateModelMenu(with: Self.fallbackModels, preferred: savedModelName)
        apply(PetSettings.current)
    }

    private func buildUI() {
        let root = NSStackView()
        root.orientation = .vertical
        root.spacing = 14
        root.edgeInsets = NSEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
        root.translatesAutoresizingMaskIntoConstraints = false

        petView.translatesAutoresizingMaskIntoConstraints = false
        petView.heightAnchor.constraint(equalToConstant: 120).isActive = true

        let title = NSTextField(labelWithString: "学习桌宠")
        title.font = .systemFont(ofSize: 22, weight: .bold)
        title.alignment = .center

        let subtitle = NSTextField(labelWithString: "连接 LM Studio，本地识屏并陪你拆解学习步骤")
        subtitle.font = .systemFont(ofSize: 13, weight: .regular)
        subtitle.textColor = .secondaryLabelColor
        subtitle.alignment = .center

        let settings = makeSettingsGrid()

        questionField.placeholderString = defaultQuestion
        questionField.font = .systemFont(ofSize: 14)

        askButton.target = self
        askButton.action = #selector(askTextOnly)
        screenButton.target = self
        screenButton.action = #selector(askWithScreenshot)
        testButton.target = self
        testButton.action = #selector(testModels)
        stopButton.target = self
        stopButton.action = #selector(stopGeneration)
        stopButton.isEnabled = false

        let buttons = NSStackView(views: [testButton, askButton, screenButton, stopButton])
        buttons.orientation = .horizontal
        buttons.distribution = .fillEqually
        buttons.spacing = 8

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true

        answerView.isEditable = false
        answerView.font = .systemFont(ofSize: 14)
        answerView.textContainerInset = NSSize(width: 10, height: 10)
        answerView.string = "先在 LM Studio 里启动本地服务器并加载模型，然后点“检测模型”。如果模型支持视觉，点“截图提问”就能让它看当前屏幕。"
        scroll.documentView = answerView

        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail

        [petView, title, subtitle, settings, questionField, buttons, scroll, statusLabel].forEach(root.addArrangedSubview)
        view.addSubview(root)

        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            root.topAnchor.constraint(equalTo: view.topAnchor),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func makeSettingsGrid() -> NSGridView {
        let serverLabel = NSTextField(labelWithString: "服务地址")
        let modelLabel = NSTextField(labelWithString: "模型")
        let tokenLabel = NSTextField(labelWithString: "Token")

        serverField.placeholderString = "http://localhost:1234/v1"
        modelMenu.target = self
        modelMenu.action = #selector(modelSelectionChanged)
        tokenField.placeholderString = "可选"

        let grid = NSGridView(views: [
            [serverLabel, serverField],
            [modelLabel, modelMenu],
            [tokenLabel, tokenField]
        ])

        grid.rowSpacing = 8
        grid.columnSpacing = 10
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).width = 270
        return grid
    }

    @objc private func testModels() {
        saveSettings()
        setBusy(true, "正在检测 LM Studio 服务...")

        LMStudioClient(
            baseURL: serverField.stringValue,
            model: selectedModelName,
            token: tokenField.stringValue
        ).listModels { [weak self] result in
            DispatchQueue.main.async {
                self?.setBusy(false, "检测完成")
                switch result {
                case .success(let models):
                    self?.populateModelMenu(with: models, preferred: self?.selectedModelName)
                    self?.saveSettings()
                    self?.answerView.string = models.isEmpty
                        ? "已连接，但没有从 /v1/models 读到模型。请确认 LM Studio 已加载模型。"
                        : "已连接。可用模型：\n\n" + models.joined(separator: "\n")
                case .failure(let error):
                    self?.show(error)
                }
            }
        }
    }

    @objc private func askTextOnly() {
        saveSettings()
        let question = currentQuestion()

        setBusy(true, "正在向本地模型提问...")
        sendQuestion(question, screenshotJPEG: nil, mode: "文字提问")
    }

    @objc private func askWithScreenshot() {
        startScreenshotQuestion()
    }

    func startScreenshotQuestion() {
        guard screenButton.isEnabled else {
            return
        }

        saveSettings()
        let question = currentQuestion()

        guard let screenshot = Screenshot.captureMainDisplayJPEG() else {
            answerView.string = """
            没有拿到屏幕截图。

            如果系统弹出了“屏幕录制”权限请求，请允许本应用，然后重新运行。
            也可以到 系统设置 > 隐私与安全性 > 屏幕录制 中给终端或本应用授权。
            """
            return
        }

        setBusy(true, "已截图，正在请求视觉模型...")
        sendQuestion(question, screenshotJPEG: screenshot, mode: "全屏截图")
    }

    func startAreaScreenshotQuestion() {
        guard screenButton.isEnabled else {
            return
        }

        saveSettings()
        let question = currentQuestion()
        setStatus("拖动选择截图区域...")

        AreaSelectionController.select { [weak self] rect in
            DispatchQueue.main.async {
                guard let self else {
                    return
                }

                guard let rect, let screenshot = Screenshot.capture(rect: rect) else {
                    self.setStatus("已取消框选")
                    return
                }

                self.setBusy(true, "已框选，正在请求视觉模型...")
                self.sendQuestion(question, screenshotJPEG: screenshot, mode: "框选截图")
            }
        }
    }

    private func sendQuestion(_ question: String, screenshotJPEG: Data?, mode: String) {
        currentQuestionForHistory = question
        currentModeForHistory = mode
        answerView.string = ""
        activeChat = LMStudioClient(
            baseURL: serverField.stringValue,
            model: selectedModelName,
            token: tokenField.stringValue
        ).chatStream(question: question, screenshotJPEG: screenshotJPEG) { [weak self] delta in
            DispatchQueue.main.async {
                self?.appendAnswer(delta)
            }
        } completion: { [weak self] result in
            DispatchQueue.main.async {
                self?.activeChat = nil
                self?.setBusy(false, "回答完成")
                self?.renderStreamingCompletion(result)
            }
        }
    }

    private func render(_ result: Result<String, Error>) {
        switch result {
        case .success(let text):
            answerView.string = Self.plainAnswerText(text)
        case .failure(let error):
            show(error)
        }
    }

    private func appendAnswer(_ delta: String) {
        if answerView.string.isEmpty {
            statusLabel.stringValue = "正在接收回答..."
        }
        answerView.string += Self.plainAnswerText(delta)
        answerView.scrollToEndOfDocument(nil)
    }

    private func renderStreamingCompletion(_ result: Result<String, Error>) {
        switch result {
        case .success(let text):
            if answerView.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                answerView.string = text.isEmpty ? "模型返回了空内容。" : Self.plainAnswerText(text)
            }
            finishAnswer()
        case .failure(let error):
            show(error)
        }
    }

    private func finishAnswer() {
        let answer = answerView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !answer.isEmpty, answer != "模型返回了空内容。" else {
            return
        }

        HistoryStore.add(
            HistoryRecord(
                date: Date(),
                mode: currentModeForHistory,
                question: currentQuestionForHistory,
                answer: answer
            )
        )

        if PetSettings.current.speechEnabled {
            speechSynthesizer.stopSpeaking()
            speechSynthesizer.startSpeaking(answer)
        }
    }

    private func show(_ error: Error) {
        answerView.string = """
        请求失败：

        \(error.localizedDescription)

        请确认：
        1. LM Studio 已打开 Developer / Local Server。
        2. 服务地址通常是 http://localhost:1234/v1。
        3. 已加载模型；截图提问需要视觉模型。
        """
        statusLabel.stringValue = "请求失败"
    }

    private func saveSettings() {
        var settings = PetSettings.current
        settings.serverURL = serverField.stringValue
        settings.modelName = selectedModelName
        settings.apiToken = tokenField.stringValue
        settings.save()
    }

    private func setBusy(_ busy: Bool, _ message: String) {
        [askButton, screenButton, testButton].forEach { $0.isEnabled = !busy }
        stopButton.isEnabled = busy
        statusLabel.stringValue = message
    }

    func setStatus(_ message: String) {
        statusLabel.stringValue = message
    }

    @objc func stopGeneration() {
        activeChat?.cancel()
        activeChat = nil
        speechSynthesizer.stopSpeaking()
        setBusy(false, "已停止")
    }

    var availableModelNames: [String] {
        modelMenu.itemArray.compactMap { item in
            item.representedObject as? String ?? item.title
        }
    }

    func apply(_ settings: PetSettings) {
        serverField.stringValue = settings.serverURL
        tokenField.stringValue = settings.apiToken
        populateModelMenu(with: availableModelNames.isEmpty ? Self.fallbackModels : availableModelNames, preferred: settings.modelName)
        view.window?.alphaValue = settings.windowOpacity
        petView.theme = PetTheme(rawValue: settings.petTheme) ?? .mint
    }

    func pushDragPhysics(horizontalDelta: CGFloat, elapsed: TimeInterval) {
        let pointerVelocity = horizontalDelta / max(elapsed, 1.0 / 120.0)
        dragTargetOffset = clamp(pointerVelocity * 0.032, min: -20, max: 20)
        dragIsReturning = false
        startDragPhysicsTimerIfNeeded()
    }

    func releaseDragPhysics() {
        dragTargetOffset = 0
        dragIsReturning = true
        startDragPhysicsTimerIfNeeded()
    }

    private func startDragPhysicsTimerIfNeeded() {
        guard dragPhysicsTimer == nil else {
            return
        }

        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.stepDragPhysics()
            }
        }
        dragPhysicsTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stepDragPhysics() {
        let dt: CGFloat = 1.0 / 60.0
        let stiffness: CGFloat = dragIsReturning ? 58 : 42
        let damping: CGFloat = dragIsReturning ? 13.5 : 12
        let acceleration = (dragTargetOffset - dragOffset) * stiffness - dragVelocity * damping

        dragVelocity += acceleration * dt
        dragOffset += dragVelocity * dt
        applyDragPhysicsTransform()

        if dragIsReturning, abs(dragOffset) < 0.08, abs(dragVelocity) < 0.08 {
            dragOffset = 0
            dragVelocity = 0
            dragTargetOffset = 0
            applyDragPhysicsTransform()
            dragPhysicsTimer?.invalidate()
            dragPhysicsTimer = nil
        }
    }

    private func applyDragPhysicsTransform() {
        guard let layer = view.layer else {
            return
        }

        let strength = min(abs(dragOffset) / 20, 1)
        let stretch = 1 + 0.016 * strength
        let squeeze = 1 - 0.008 * strength
        let transform = CATransform3DConcat(
            CATransform3DMakeTranslation(dragOffset, 0, 0),
            CATransform3DMakeScale(stretch, squeeze, 1)
        )

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = transform
        CATransaction.commit()
    }

    private func clamp(_ value: CGFloat, min minValue: CGFloat, max maxValue: CGFloat) -> CGFloat {
        min(max(value, minValue), maxValue)
    }

    private func currentQuestion() -> String {
        let typed = questionField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? defaultQuestion : typed
    }

    private var savedModelName: String {
        PetSettings.current.modelName
    }

    private var selectedModelName: String {
        modelMenu.selectedItem?.representedObject as? String
            ?? modelMenu.selectedItem?.title
            ?? savedModelName
    }

    @objc private func modelSelectionChanged() {
        saveSettings()
    }

    private func populateModelMenu(with models: [String], preferred: String?) {
        var sourceModels = models.isEmpty ? Self.fallbackModels : models
        if let preferred, !preferred.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            sourceModels.insert(preferred, at: 0)
        }
        let uniqueModels = orderedUnique(sourceModels)
        let selected = preferred.flatMap { uniqueModels.contains($0) ? $0 : nil }
            ?? uniqueModels.first
            ?? "local-model"

        modelMenu.removeAllItems()
        for model in uniqueModels {
            modelMenu.addItem(withTitle: displayName(for: model))
            modelMenu.lastItem?.representedObject = model
            modelMenu.lastItem?.toolTip = model
        }

        if let index = uniqueModels.firstIndex(of: selected) {
            modelMenu.selectItem(at: index)
        }
    }

    private func orderedUnique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { value in
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !seen.contains(trimmed) else {
                return false
            }

            seen.insert(trimmed)
            return true
        }
    }

    private func displayName(for model: String) -> String {
        if model.count <= 30 {
            return model
        }

        let prefix = model.prefix(18)
        let suffix = model.suffix(9)
        return "\(prefix)...\(suffix)"
    }

    private static func plainAnswerText(_ text: String) -> String {
        var output = text
        let replacements = [
            "**": "",
            "__": "",
            "`": "",
            "### ": "",
            "## ": "",
            "# ": ""
        ]

        for (source, target) in replacements {
            output = output.replacingOccurrences(of: source, with: target)
        }

        let lines = output.split(separator: "\n", omittingEmptySubsequences: false)
        output = lines.map { line in
            var cleaned = String(line)
            while cleaned.hasPrefix(" ") {
                cleaned.removeFirst()
            }
            if cleaned.hasPrefix("* ") || cleaned.hasPrefix("- ") {
                cleaned = String(cleaned.dropFirst(2))
            }
            return cleaned
        }.joined(separator: "\n")

        return output
    }
}

