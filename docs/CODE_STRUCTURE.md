# Code Structure

当前项目是一个 Swift Package，应用代码位于：

```text
Sources/LearnPet/
```

## 主要模块

```text
Sources/LearnPet/
├── AppDelegate.swift
├── AreaSelection.swift
├── HistoryWindowController.swift
├── LMStudioClient.swift
├── PetFaceView.swift
├── PetSettings.swift
├── PetViewController.swift
├── Screenshot.swift
├── SettingsWindowController.swift
└── main.swift
```

## 文件职责

- `main.swift`：应用入口，只创建 `NSApplication` 和 `AppDelegate`
- `AppDelegate.swift`：应用生命周期、菜单栏、全局快捷键、窗口显示/隐藏动画
- `PetSettings.swift`：应用设置、历史记录数据结构和本地存储
- `PetViewController.swift`：主界面、提问流程、停止生成、历史写入、朗读
- `SettingsWindowController.swift`：设置窗口
- `HistoryWindowController.swift`：历史记录窗口
- `PetFaceView.swift`：桌宠形象、主题和呼吸动画
- `Screenshot.swift`：全屏截图和区域截图
- `AreaSelection.swift`：框选截图遮罩窗口和选择逻辑
- `LMStudioClient.swift`：OpenAI-compatible API 客户端和流式响应读取
