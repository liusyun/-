import Cocoa
import Foundation

final class HistoryWindowController: NSWindowController {
    private let textView = NSTextView()

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 520),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "学习历史"
        window.level = .statusBar
        super.init(window: window)
        buildUI()
        reload()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func reload() {
        let records = HistoryStore.load()
        if records.isEmpty {
            textView.string = "还没有历史记录。"
            return
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        textView.string = records.map { record in
            """
            \(formatter.string(from: record.date))  \(record.mode)

            问题：
            \(record.question)

            回答：
            \(record.answer)

            ----------------------------------------
            """
        }.joined(separator: "\n\n")
    }

    private func buildUI() {
        let root = NSStackView()
        root.orientation = .vertical
        root.spacing = 10
        root.edgeInsets = NSEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        root.translatesAutoresizingMaskIntoConstraints = false

        textView.isEditable = false
        textView.font = .systemFont(ofSize: 13)
        textView.textContainerInset = NSSize(width: 10, height: 10)

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.documentView = textView

        let copyButton = NSButton(title: "复制全部", target: self, action: #selector(copyAll))
        let clearButton = NSButton(title: "清空历史", target: self, action: #selector(clearHistory))
        let buttons = NSStackView(views: [copyButton, clearButton])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        root.addArrangedSubview(scroll)
        root.addArrangedSubview(buttons)
        window?.contentView?.addSubview(root)

        if let contentView = window?.contentView {
            NSLayoutConstraint.activate([
                root.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
                root.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
                root.topAnchor.constraint(equalTo: contentView.topAnchor),
                root.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
                scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 420)
            ])
        }
    }

    @objc private func copyAll() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(textView.string, forType: .string)
    }

    @objc private func clearHistory() {
        HistoryStore.clear()
        reload()
    }
}

