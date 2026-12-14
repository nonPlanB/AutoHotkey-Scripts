#Requires AutoHotkey v2.0
#SingleInstance Force

; ==============================================================================
; 1. 菜单配置中心
; ==============================================================================

global ToolsMenu := Menu()
global g_TargetHwnd := 0  ; 记录鼠标呼出菜单时锁定的目标窗口句柄

; 菜单绑定列表
ToolsMenu.Add("📋 复制纯文件名`tCtrl+Alt+Z", (*) => Action_CopyFileName())
ToolsMenu.Add("📦 运行 Repomix`tCtrl+Alt+R",  (*) => Action_RunRepomix())
ToolsMenu.Add() ; 分割线
ToolsMenu.Add("⚡ 打开 PowerShell`tCtrl+Alt+P", (*) => Action_OpenPowerShell())
ToolsMenu.Add("💻 打开 CMD`tCtrl+Alt+C",        (*) => Action_OpenCMD())


; ==============================================================================
; 2. 窗口范围与触发绑定
; ==============================================================================

; 仅在鼠标指向文件列表时截获中键，标签栏等区域保留原生行为
#HotIf GetToolsMenuTarget()
MButton::ShowToolsMenu()

; 仅在资源管理器及桌面环境中生效
#HotIf WinActive("ahk_class CabinetWClass") or WinActive("ahk_class ExploreWClass") or WinActive("ahk_class Progman") or WinActive("ahk_class WorkerW")

; --- 独立直达快捷键 ---
^!z::Action_CopyFileName()    ; Ctrl + Alt + Z
^!r::Action_RunRepomix()      ; Ctrl + Alt + R
^!p::Action_OpenPowerShell()  ; Ctrl + Alt + P -> 唤起 PowerShell
^!c::Action_OpenCMD()         ; Ctrl + Alt + C -> 唤起 CMD

#HotIf


; ==============================================================================
; 3. 菜单与窗口调度
; ==============================================================================

/**
 * 弹出菜单前强制激活并锁定鼠标所在的窗口
 */
ShowToolsMenu() {
    global g_TargetHwnd
    ; 按下时确定目标，避免释放中键前鼠标移动导致目标改变
    hwnd := GetToolsMenuTarget()
    KeyWait "MButton"
    if !hwnd
        return

    try {
        WinActivate("ahk_id " hwnd)
        if !WinWaitActive("ahk_id " hwnd,, 0.5) {
            ShowTip("⚠️ 无法激活目标窗口，请重试")
            return
        }
        g_TargetHwnd := hwnd
        ToolsMenu.Show()
    } catch as err {
        ShowTip("⚠️ 无法打开工具菜单：`n" err.Message)
    } finally {
        g_TargetHwnd := 0
    }
}


; ==============================================================================
; 4. 功能动作层
; ==============================================================================

/**
 * 功能 1：复制当前选中文件的纯文件名
 */
Action_CopyFileName(targetHwnd := 0) {
    hwnd := targetHwnd ? targetHwnd : (g_TargetHwnd ? g_TargetHwnd : WinActive("A"))
    copied := false
    clipboardChanged := false
    try {
        if !hwnd
            throw Error("未找到目标窗口")
        WinActivate("ahk_id " hwnd)
        if !WinWaitActive("ahk_id " hwnd,, 0.5)
            throw Error("无法激活目标窗口")

        savedClipboard := ClipboardAll()
        A_Clipboard := ""
        clipboardChanged := true
        Send "^+c" ; 模拟 Win11 路径复制

        if !ClipWait(0.6) {
            ShowTip("⚠️ 未检测到选中的文件，请先鼠标单击选中")
            return
        }

        result := ""
        Loop Parse A_Clipboard, "`n", "`r" {
            cleanPath := Trim(A_LoopField, '"')
            if (cleanPath == "")
                continue
            ; 地址栏、重命名框中的普通文本不应当作文件路径处理
            if !RegExMatch(cleanPath, "i)^(?:[a-z]:\\|\\\\[^\\]+\\[^\\]+(?:\\|$))") {
                ShowTip("⚠️ 未获取到有效文件路径，请先选中文件")
                return
            }
            SplitPath cleanPath, &fileName
            if (fileName == "") {
                ShowTip("⚠️ 未获取到有效文件名")
                return
            }
            result .= fileName "`n"
        }
        result := RTrim(result, "`n")
        if (result == "") {
            ShowTip("⚠️ 未检测到选中的文件")
            return
        }
        A_Clipboard := result
        copied := true
        ShowTip("✅ 已复制文件名：`n" result)
    } catch as err {
        ShowTip("⚠️ 复制文件名失败：`n" err.Message)
    } finally {
        if (clipboardChanged && !copied) {
            try A_Clipboard := savedClipboard
            catch as err
                ShowTip("⚠️ 剪贴板恢复失败：`n" err.Message, -4000)
        }
    }
}

/**
 * 功能 2：在目标窗口真实路径下运行 Repomix
 */
Action_RunRepomix(targetHwnd := 0) {
    ; 单独传入工作目录，不拼接进 PowerShell 代码。
    ; 使用 npx.cmd，避免 npx.ps1 被 PowerShell 执行策略拦截。
    script := "
    (
    Set-Location -LiteralPath ([Environment]::CurrentDirectory) -ErrorAction Stop
    if (-not (Get-Command npx.cmd -CommandType Application -ErrorAction SilentlyContinue)) {
        Write-Host 'npx.cmd was not found. Install Node.js and check PATH.' -ForegroundColor Red
    } else {
        & npx.cmd repomix --style markdown
        if ($LASTEXITCODE -ne 0) {
            Write-Host ('Repomix failed (exit code {0}). See output above.' -f $LASTEXITCODE) -ForegroundColor Red
        }
    }
    )"
    command := '"' A_WinDir '\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NoExit -Command "' script '"'
    if RunInExplorerDirectory(command, "Repomix", targetHwnd)
        ShowTip("🚀 已打开 Repomix 控制台，请查看执行结果")
}

/**
 * 功能 3：在当前目录下唤起 PowerShell
 */
Action_OpenPowerShell(targetHwnd := 0) {
    ; PowerShell 启动时可能将含方括号的目录作为通配符处理，显式按字面值定位。
    command := '"' A_WinDir '\System32\WindowsPowerShell\v1.0\powershell.exe" -NoExit -Command "Set-Location -LiteralPath ([Environment]::CurrentDirectory) -ErrorAction Stop"'
    RunInExplorerDirectory(command, "PowerShell", targetHwnd)
}

/**
 * 功能 4：在当前目录下唤起 CMD
 */
Action_OpenCMD(targetHwnd := 0) {
    RunInExplorerDirectory('"' A_ComSpec '"', "CMD", targetHwnd)
}


; ==============================================================================
; 5. 底层工具库（Utils）
; ==============================================================================

/**
 * 仅当鼠标位于 Shell 文件视图（含桌面图标区）时返回目标窗口。
 * 不截获标签栏、地址栏、导航栏以及其他应用的中键。
 */
GetToolsMenuTarget() {
    try {
        MouseGetPos ,, &hwnd, &controlHwnd, 2
        if !hwnd || !(WinGetClass(hwnd) ~= "^(CabinetWClass|ExploreWClass|Progman|WorkerW)$")
            return 0
        while controlHwnd && controlHwnd != hwnd {
            if (WinGetClass(controlHwnd) == "SHELLDLL_DefView")
                return hwnd
            controlHwnd := DllCall("GetParent", "ptr", controlHwnd, "ptr")
        }
    }
    return 0
}

/**
 * 统一校验真实目录，并报告解析或进程启动失败。
 */
RunInExplorerDirectory(command, toolName, targetHwnd := 0) {
    hwnd := targetHwnd ? targetHwnd : (g_TargetHwnd ? g_TargetHwnd : WinActive("A"))
    try {
        targetDir := GetActiveExplorerPath(hwnd)
        if (targetDir == "" || !DirExist(targetDir)) {
            ShowTip("⚠️ 当前不是可访问的文件夹，请进入实际目录后重试")
            return false
        }
        ; CMD 不支持 UNC 工作目录，会悄悄退回 Windows 目录。
        if (toolName == "CMD" && SubStr(targetDir, 1, 2) == "\\") {
            ShowTip("⚠️ CMD 不支持直接使用网络共享目录，请改用 PowerShell")
            return false
        }
        RunWithFreshEnvironment(command, targetDir)
        return true
    } catch as err {
        ShowTip("⚠️ 无法启动 " toolName "：`n" err.Message, -4000)
        return false
    }
}

; 每次为子进程重新读取系统和当前用户环境，避免继承常驻脚本启动时的旧 PATH。
RunWithFreshEnvironment(command, targetDir) {
    token := env := 0
    ; TOKEN_QUERY | TOKEN_DUPLICATE
    if !DllCall("Advapi32\OpenProcessToken", "Ptr", -1, "UInt", 0xA, "Ptr*", &token)
        throw OSError()
    try {
        if !DllCall("Userenv\CreateEnvironmentBlock", "Ptr*", &env, "Ptr", token, "Int", false)
            throw OSError()
    } finally {
        DllCall("CloseHandle", "Ptr", token)
    }

    try {
        ; CreateProcessW 需要可写命令行，工作目录独立传入。
        cmdLine := Buffer(StrPut(command, "UTF-16"))
        StrPut(command, cmdLine, "UTF-16")
        startup := Buffer(A_PtrSize == 8 ? 104 : 68, 0)
        NumPut("UInt", startup.Size, startup)
        info := Buffer(2 * A_PtrSize + 8, 0)
        ; CREATE_UNICODE_ENVIRONMENT | CREATE_NEW_CONSOLE
        if !DllCall("CreateProcessW", "Ptr", 0, "Ptr", cmdLine, "Ptr", 0, "Ptr", 0,
            "Int", false, "UInt", 0x410, "Ptr", env, "Str", targetDir, "Ptr", startup, "Ptr", info)
            throw OSError()
        DllCall("CloseHandle", "Ptr", NumGet(info, 0, "Ptr"))
        DllCall("CloseHandle", "Ptr", NumGet(info, A_PtrSize, "Ptr"))
    } finally {
        DllCall("Userenv\DestroyEnvironmentBlock", "Ptr", env)
    }
}

/**
 * 精准获取指定资源管理器窗口当前激活标签页的真实路径
 */
GetActiveExplorerPath(targetHwnd := 0) {
    hwnd := targetHwnd ? targetHwnd : WinActive("A")
    if !hwnd
        return ""

    ; 1. 桌面环境判断
    try {
        winClass := WinGetClass(hwnd)
        if (winClass ~= "Progman|WorkerW") {
            return A_Desktop
        }
    }

    ; 2. 获取 Windows 11 当前活动 Tab 的控件句柄
    ; Win 11 中置顶的活动标签页句柄为 ShellTabWindowClass1
    activeTab := 0
    try activeTab := ControlGetHwnd("ShellTabWindowClass1", hwnd)
    catch
        try activeTab := ControlGetHwnd("TabWindowClass1", hwnd)

    shell := ComObject("Shell.Application")

    ; 3. 遍历 Shell 视图对象，精确定位活动标签
    for w in shell.Windows {
        try {
            if (w.hwnd != hwnd)
                continue

            if activeTab {
                ; 通过 IShellBrowser::GetWindow (vtable 索引 3) 获取该 Tab 对象的真实句柄并比对
                static IID_IShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
                shellBrowser := ComObjQuery(w, IID_IShellBrowser, IID_IShellBrowser)
                ComCall(3, shellBrowser, "ptr*", &thisTab := 0)
                if (thisTab != activeTab)
                    continue
            }

            path := w.Document.Folder.Self.Path
            if (path != "")
                return path
        }
    }

    ; 已检测到标签页却未匹配时，不退回其他标签，避免在错误目录执行命令。
    return ""
}

/**
 * 统一气泡提示
 */
ShowTip(text, duration := -1500) {
    ToolTip text
    SetTimer () => ToolTip(), duration
}
