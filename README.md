# 学习桌宠

学习桌宠是一个运行在 macOS 上的小助手。你可以把它接到 LM Studio 的本地模型，也可以换成自己的 OpenAI-compatible API。

## 功能

- 支持 LM Studio 本地服务，默认兼容 `http://127.0.0.1:1234/v1`
- 支持自定义 OpenAI-compatible API，例如 OpenAI、OpenRouter、DeepSeek 或自建转发服务
- 支持文字提问、全屏截图提问、框选区域截图提问
- 回答会流式显示，可以中途停止
- 模型可以从列表选择，也可以手动填写模型名
- 菜单栏里可以显示/隐藏、截图提问、框选截图、停止生成、查看历史、打开设置和退出
- 自动保存最近 50 条问答历史，方便回看和复制
- 设置里可以调整 API、模型、透明度、多桌面显示、语音朗读和桌宠颜色
- 桌宠有简单的滑入/隐藏动画和轻微呼吸动画

## 截图与演示

这里后面可以放几张图或 GIF：

- 主窗口
- 设置窗口
- 菜单栏菜单
- 框选截图流程
- LM Studio 配置方式

建议素材放在 `docs/assets/` 目录下。

## 环境要求

- macOS 13 或更高版本
- Xcode Command Line Tools / Swift 工具链
- LM Studio，或一个兼容 OpenAI 接口的 API 服务
- 截图功能需要授予 macOS 屏幕录制权限

## 使用 LM Studio

1. 打开 LM Studio。
2. 进入 Developer / Local Server。
3. 启动本地服务。
4. 加载一个模型。

LM Studio 显示的地址通常是：

```text
http://127.0.0.1:1234
```

应用里可以填：

```text
http://127.0.0.1:1234/v1
```

如果你直接复制 `http://127.0.0.1:1234`，应用也会自动补成 OpenAI-compatible 的 `/v1` 接口。

截图提问需要视觉模型；如果加载的是普通文本模型，只能使用文字提问。

## 使用自己的 API

打开菜单栏里的“设置”，把 API 类型改成“自定义 OpenAI 兼容 API”，然后填写：

- 服务地址，例如 `https://api.openai.com/v1`
- 模型名，例如 `gpt-4.1-mini`
- API Key

只要服务兼容 `/v1/chat/completions`，理论上就可以接入。截图提问还要求模型支持图像输入。

## 运行

开发时可以直接运行：

```bash
swift run
```

更推荐打包成 `.app` 再使用：

```bash
zsh Scripts/package-app.sh
open build/LearnPet.app
```

如果你要测试菜单栏、多桌面、全屏 Space 或屏幕录制权限，建议用 `.app` 方式。`swift run` 启动的是临时命令行进程，macOS 对它的窗口和 Space 管理会更别扭。

第一次使用截图功能时，系统可能会弹出屏幕录制权限请求。允许后如果仍然无法截图，重新打开应用即可。

## 快捷键

| 快捷键 | 功能 |
| --- | --- |
| `Option+H` | 隐藏桌宠 |
| `Option+S` | 显示桌宠，并开始全屏截图提问 |
| `Option+A` | 框选区域截图提问 |
| `Esc` | 取消框选截图 |

