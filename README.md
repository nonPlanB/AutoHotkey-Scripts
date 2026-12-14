# AutoHotkey Scripts (Windows 资源管理器效能工具箱)

基于 **AutoHotkey v2** 开发的 Windows 资源管理器（File Explorer）增强工具集合。提供独立的编译版 `.exe` 可执行文件（开箱即用，无需安装 AHK 环境）以及规范解耦的 `.ahk` 源码，方便日常使用与持续扩展。

---

## ✨ 核心特性

* **🖱️ 极速专属快捷菜单 (`鼠标滚轮中键`)**
  * 在资源管理器文件列表或桌面图标区的空白/文件处单击**鼠标滚轮中键**，瞬间唤出轻量级功能面板。
  * 标签栏、地址栏和导航栏保留原生中键行为，不会拦截中键关闭标签页。
  * **避开 Win11 痛点**：无需修改注册表，永不被系统折叠进“显示更多选项”（二级菜单）；同时彻底避开系统 `Alt` 键导致的菜单瞬间关闭与焦点冲突。

* **🎯 深度适配 Win11 多标签页与多窗口精准定位**
  * 解决多开资源管理器时焦点漂移、始终锁定在第一个标签页的常见 Bug。
  * 采用 Windows 原生 `IShellBrowser` COM 接口与活动标签页句柄比对，识别目标窗口活动标签的真实物理路径；无法匹配时停止操作，避免误用其他标签页的目录。

* **⚡ 当前目录直达终端 (`PowerShell` & `CMD`)**
  * 支持在当前文件夹路径下一键快速唤起 PowerShell (`Ctrl + Alt + P`) 或 CMD (`Ctrl + Alt + C`)，告别在地址栏手动输入的繁琐流程。
  * 每次启动 PowerShell、CMD 或 Repomix 时，都会重新读取 Windows 系统和用户环境变量。修改 PATH 后重新按快捷键即可生效。已打开的终端保持原样，其他进程临时设置的变量不会传入。

* **📋 复制纯文件名 (`Ctrl + Alt + Z`)**
  * 一键提取选中单/多文件的纯文件名（自动去除完整路径与 Win11 原生复制带有的双引号）。
  * 没有选中文件、复制超时或获取到无效内容时，恢复操作前的剪贴板内容（包括图片等格式）。

* **📦 运行 Repomix 代码打包 (`Ctrl + Alt + R`)**
  * 在当前文件夹路径下直接拉起 PowerShell 执行 `npx repomix --style markdown`，执行完毕后保留控制台便于排查输出日志。
  * 使用独立工作目录参数，避免空格、单引号、方括号等路径字符被当作命令解释；通过 `npx.cmd` 调用，避免 `npx.ps1` 的执行策略限制。
  * 缺少 `npx.cmd` 或 Repomix 返回失败状态时，在控制台显示明确提示。

* **🛡️ 目录与启动错误处理**
  * 在“此电脑”等虚拟位置、目录已删除或不可访问时停止执行并提示；进程启动失败时显示错误原因。
  * CMD 不支持 UNC 网络共享工作目录，遇到此类目录会提示改用 PowerShell，避免意外进入 Windows 目录。

* **🧩 模块化解耦架构**
  * 菜单配置层、热键捕获层、动作执行层（Action）、底层工具库（Utils）彻底分离，方便随时追加自定义脚本。

---

## ⌨️ 快捷键速查

| 触发方式                     | 作用场景              | 功能说明                                          |
| ---------------------------- | --------------------- | ------------------------------------------------- |
| **`鼠标滚轮中键 (MButton)`** | 资源管理器 / 电脑桌面 | 呼出专属功能工具箱菜单                            |
| **`Ctrl + Alt + P`**         | 资源管理器 / 电脑桌面 | 在当前目录下直接打开 **PowerShell**               |
| **`Ctrl + Alt + C`**         | 资源管理器 / 电脑桌面 | 在当前目录下直接打开 **CMD**                      |
| **`Ctrl + Alt + Z`**         | 资源管理器 / 电脑桌面 | 提取并复制选中文件的**纯文件名**                  |
| **`Ctrl + Alt + R`**         | 资源管理器 / 电脑桌面 | 在当前目录执行 **`npx repomix --style markdown`** |

---

## 🚀 快速上手

### 方式一：直接运行 EXE（推荐）

1. 下载仓库中的 `ExplorerTools.exe`（由 AHK v2 官方编译器打包）。
2. 双击运行即可，无需安装 AutoHotkey 运行环境。

### 方式二：源码运行

1. 确保电脑已安装 [AutoHotkey v2.0+](https://www.autohotkey.com/)。
2. 双击运行 `ExplorerTools.ahk`。

---

## ⚙️ 开机自启设置（手动配置）

建议将脚本设置为开机自启，保证每次打开文件资源管理器随时可用：

1. 按下键盘快捷键 **`Win + R`** 打开运行窗口。
2. 输入 **`shell:startup`** 并按回车，系统将打开 Windows 启动文件夹。
3. 对你的 `ExplorerTools.exe`（或 `ExplorerTools.ahk`）点击右键，选择 **“创建快捷方式”**。
4. 将生成的快捷方式复制或剪切到刚打开的 `startup` 文件夹中即可。

---

## 🛠️ 二次开发与功能扩展

本项目代码严格分层，若需在此脚本中添加新工具，只需两步：

### 第一步：在动作层编写功能逻辑

在 `ExplorerTools.ahk` 的 `4. 功能动作层` 添加独立函数：

```autohotkey
Action_MyCustomTool(targetHwnd := 0) {
    hwnd := targetHwnd ? targetHwnd : (g_TargetHwnd ? g_TargetHwnd : WinActive("A"))
    targetDir := GetActiveExplorerPath(hwnd) ; 获取当前活动窗口真实路径
    if (targetDir == "") {
        ShowTip("⚠️ 无法识别当前路径")
        return
    }
    
    ; 编写具体操作，例如启动自定义程序或命令行
    Run('powershell.exe -NoExit -Command "your-command-here"', targetDir)
    ShowTip("✅ 已启动自定义命令")
}
```

### 第二步：注册到菜单中心

在 `1. 菜单配置中心` 追加一行：

```autohotkey
ToolsMenu.Add("🚀 启动我的工具", (*) => Action_MyCustomTool())
```

*(若需要分配独立快捷键，在 `#HotIf` 区块内额外绑定即可)*

## 📄 License

MIT License © [nonPlanB](https://github.com/nonPlanB/nonPlanB)
