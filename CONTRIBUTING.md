# Contributing

感谢你愿意为学习桌宠贡献代码、设计或反馈。

## 本地开发

克隆项目后运行：

```bash
swift build
swift run
```

打包成 `.app`：

```bash
zsh Scripts/package-app.sh
open build/LearnPet.app
```

多桌面、全屏 Space、菜单栏和屏幕录制权限相关问题，请优先用 `.app` 方式测试。

## 提交 Issue

提交 bug 时请尽量包含：

- macOS 版本
- 运行方式：`swift run` 或 `.app`
- 使用的模型服务：LM Studio 或自定义 API
- 复现步骤
- 期望行为和实际行为
- 相关截图或录屏

提交功能建议时请说明：

- 使用场景
- 希望的交互方式
- 是否影响截图、隐私或 API 调用

## 提交 PR

PR 建议遵循：

- 保持改动聚焦，一次 PR 解决一个主题
- UI 改动请附截图或录屏
- 涉及 API、截图、隐私、权限的改动请同步更新文档
- 提交前运行 `swift build`

## 代码结构建议

当前原型集中在 `Sources/LearnPet/main.swift`。后续欢迎逐步拆分：

- `AppDelegate.swift`
- `PetViewController.swift`
- `SettingsWindowController.swift`
- `HistoryWindowController.swift`
- `LMStudioClient.swift`
- `Screenshot.swift`
- `AreaSelection.swift`
- `PetSettings.swift`
- `PetFaceView.swift`

拆分 PR 请尽量只移动代码，不混入行为改动，方便 review。

## 风格

- 优先使用 AppKit 原生控件
- 保持界面轻量，不做过度装饰
- 对截图和 API Key 相关功能保持隐私优先
- 中文文案要清楚、短句、避免术语堆叠
