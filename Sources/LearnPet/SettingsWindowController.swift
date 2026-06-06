import Cocoa
import Foundation

final class SettingsWindowController: NSWindowController {
    var onSave: ((PetSettings) -> Void)?

    private let providerMenu = NSPopUpButton()
    private let serverField = NSTextField()
    private let modelMenu = NSPopUpButton()
    private let customModelField = NSTextField()
    private let tokenField = NSSecureTextField()
    private let opacitySlider = NSSlider(value: 1, minValue: 0.65, maxValue: 1, target: nil, action: nil)
    private let opacityLabel = NSTextField(labelWithString: "100%")
    private let spacesCheckbox = NSButton(checkboxWithTitle: "在所有桌面 / 全屏页面显示", target: nil, action: nil)
    private let speechCheckbox = NSButton(checkboxWithTitle: "回答完成后朗读", target: nil, action: nil)
    private let themeMenu = NSPopUpButton()
    private var models: [String]

    init(settings: PetSettings, models: [String]) {
        self.models = models.isEmpty ? PetViewController.fallbackModels : models
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 405),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "学习桌宠设置"
        window.level = .statusBar
        super.init(window: window)
        buildUI()
        update(settings: settings, models: models)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(settings: PetSettings, models: [String]) {
        if !models.isEmpty {
            self.models = models
        }
        populateProviders(preferred: settings.apiProvider)
        serverField.stringValue = settings.serverURL
        customModelField.stringValue = settings.modelName
        tokenField.stringValue = settings.apiToken
        opacitySlider.doubleValue = Double(settings.windowOpacity)
        opacityLabel.stringValue = "\(Int(settings.windowOpacity * 100))%"
        spacesCheckbox.state = settings.showOnAllSpaces ? .on : .off
        speechCheckbox.state = settings.speechEnabled ? .on : .off
        populateThemes(preferred: settings.petTheme)
        populateModels(preferred: settings.modelName)
    }

    private func buildUI() {
        let root = NSStackView()
        root.orientation = .vertical
        root.spacing = 14
        root.edgeInsets = NSEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
        root.translatesAutoresizingMaskIntoConstraints = false

        populateProviders(preferred: PetSettings.current.apiProvider)
        providerMenu.target = self
        providerMenu.action = #selector(providerChanged)
        serverField.placeholderString = "http://127.0.0.1:1234/v1"
        customModelField.placeholderString = "例如 gpt-4.1-mini / deepseek-chat"
        tokenField.placeholderString = "可选"
        opacitySlider.target = self
        opacitySlider.action = #selector(opacityChanged)

        let opacityRow = NSStackView(views: [opacitySlider, opacityLabel])
        opacityRow.orientation = .horizontal
        opacityRow.spacing = 10
        opacityLabel.widthAnchor.constraint(equalToConstant: 44).isActive = true

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "API 类型"), providerMenu],
            [NSTextField(labelWithString: "服务地址"), serverField],
            [NSTextField(labelWithString: "模型列表"), modelMenu],
            [NSTextField(labelWithString: "自定义模型"), customModelField],
            [NSTextField(labelWithString: "API Key"), tokenField],
            [NSTextField(labelWithString: "透明度"), opacityRow],
            [NSTextField(labelWithString: "形象"), themeMenu],
            [NSTextField(labelWithString: ""), spacesCheckbox],
            [NSTextField(labelWithString: ""), speechCheckbox]
        ])
        grid.rowSpacing = 10
        grid.columnSpacing = 12
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).width = 300

        let cancelButton = NSButton(title: "取消", target: self, action: #selector(closeSettings))
        let saveButton = NSButton(title: "保存", target: self, action: #selector(saveSettings))
        saveButton.keyEquivalent = "\r"

        let buttons = NSStackView(views: [cancelButton, saveButton])
        buttons.orientation = .horizontal
        buttons.alignment = .trailing
        buttons.spacing = 8

        root.addArrangedSubview(grid)
        root.addArrangedSubview(buttons)
        window?.contentView?.addSubview(root)

        if let contentView = window?.contentView {
            NSLayoutConstraint.activate([
                root.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
                root.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
                root.topAnchor.constraint(equalTo: contentView.topAnchor),
                root.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
            ])
        }
    }

    private func populateProviders(preferred: String) {
        if providerMenu.numberOfItems == 0 {
            let providers: [(String, String)] = [
                ("lmstudio", "LM Studio 本地"),
                ("openai-compatible", "自定义 OpenAI 兼容 API")
            ]
            for provider in providers {
                providerMenu.addItem(withTitle: provider.1)
                providerMenu.lastItem?.representedObject = provider.0
            }
        }

        if let index = providerMenu.itemArray.firstIndex(where: { $0.representedObject as? String == preferred }) {
            providerMenu.selectItem(at: index)
        }
    }

    @objc private func providerChanged() {
        let provider = providerMenu.selectedItem?.representedObject as? String
        if provider == "openai-compatible", serverField.stringValue.contains("localhost") || serverField.stringValue.contains("127.0.0.1") {
            serverField.stringValue = "https://api.openai.com/v1"
        } else if provider == "lmstudio", serverField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            serverField.stringValue = "http://127.0.0.1:1234/v1"
        }
    }

    private func populateModels(preferred: String) {
        modelMenu.removeAllItems()
        let uniqueModels = orderedUnique(models + [preferred])
        for model in uniqueModels {
            modelMenu.addItem(withTitle: displayName(for: model))
            modelMenu.lastItem?.representedObject = model
            modelMenu.lastItem?.toolTip = model
        }

        if let index = uniqueModels.firstIndex(of: preferred) {
            modelMenu.selectItem(at: index)
        } else if !uniqueModels.isEmpty {
            modelMenu.selectItem(at: 0)
        }
    }

    private func populateThemes(preferred: String) {
        themeMenu.removeAllItems()
        for theme in PetTheme.allCases {
            themeMenu.addItem(withTitle: theme.title)
            themeMenu.lastItem?.representedObject = theme.rawValue
        }

        if let index = PetTheme.allCases.firstIndex(where: { $0.rawValue == preferred }) {
            themeMenu.selectItem(at: index)
        }
    }

    @objc private func opacityChanged() {
        opacityLabel.stringValue = "\(Int(opacitySlider.doubleValue * 100))%"
    }

    @objc private func closeSettings() {
        close()
    }

    @objc private func saveSettings() {
        let customModel = customModelField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let settings = PetSettings(
            serverURL: serverField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines),
            modelName: customModel.isEmpty ? (modelMenu.selectedItem?.representedObject as? String ?? modelMenu.selectedItem?.title ?? "") : customModel,
            apiToken: tokenField.stringValue,
            windowOpacity: CGFloat(opacitySlider.doubleValue),
            showOnAllSpaces: spacesCheckbox.state == .on,
            speechEnabled: speechCheckbox.state == .on,
            petTheme: themeMenu.selectedItem?.representedObject as? String ?? PetTheme.mint.rawValue,
            apiProvider: providerMenu.selectedItem?.representedObject as? String ?? "lmstudio"
        )
        onSave?(settings)
        close()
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

        return "\(model.prefix(18))...\(model.suffix(9))"
    }
}

