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

; 仅在资源管理器及桌面环境中生效
#HotIf WinActive("ahk_class CabinetWClass") or WinActive("ahk_class ExploreWClass") or WinActive("ahk_class Progman") or WinActive("ahk_class WorkerW")

; --- 呼出菜单：鼠标滚轮中键单击 ---
MButton::ShowToolsMenu()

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
    KeyWait "MButton"

    MouseGetPos ,, &hoverHwnd
    if hoverHwnd && (WinGetClass(hoverHwnd) ~= "CabinetWClass|ExploreWClass|Progman|WorkerW") {
        WinActivate("ahk_id " hoverHwnd)
        WinWaitActive("ahk_id " hoverHwnd,, 0.5) ; 显式等待窗口就绪，避免异步焦点延迟
        global g_TargetHwnd := hoverHwnd
    } else {
        global g_TargetHwnd := WinActive("A")
    }

    ToolsMenu.Show()
    global g_TargetHwnd := 0 ; 菜单执行完毕后重置锁定的句柄
}


; ==============================================================================
; 4. 功能动作层
; ==============================================================================

/**
 * 功能 1：复制当前选中文件的纯文件名
 */
Action_CopyFileName(targetHwnd := 0) {
    hwnd := targetHwnd ? targetHwnd : (g_TargetHwnd ? g_TargetHwnd : WinActive("A"))
    if hwnd
        WinActivate("ahk_id " hwnd)

    A_Clipboard := ""
    Send "^+c" ; 模拟 Win11 路径复制
    
    if !ClipWait(0.6) {
        ShowTip("⚠️ 未检测到选中的文件，请先鼠标单击选中")
        return
    }
    
    result := ""
    Loop Parse A_Clipboard, "`n", "`r" {
        cleanPath := StrReplace(A_LoopField, '"', '')
        if (cleanPath != "") {
            SplitPath cleanPath, &fileName
            result .= fileName "`n"
        }
    }
    result := RTrim(result, "`n")
    
    if (result != "") {
        A_Clipboard := result
        ShowTip("✅ 已复制文件名：`n" result)
    }
}

/**
 * 功能 2：在目标窗口真实路径下运行 Repomix
 */
Action_RunRepomix(targetHwnd := 0) {
    hwnd := targetHwnd ? targetHwnd : (g_TargetHwnd ? g_TargetHwnd : WinActive("A"))
    targetDir := GetActiveExplorerPath(hwnd)
    if (targetDir == "") {
        ShowTip("⚠️ 无法识别当前资源管理器目录路径")
        return
    }

    ShowTip("🚀 正在启动 Repomix...`n" targetDir)
    
    cmd := 'powershell.exe -NoExit -Command "Set-Location \`"' targetDir '\`"; npx repomix --style markdown"'
    Run(cmd, targetDir)
}

/**
 * 功能 3：在当前目录下唤起 PowerShell
 */
Action_OpenPowerShell(targetHwnd := 0) {
    hwnd := targetHwnd ? targetHwnd : (g_TargetHwnd ? g_TargetHwnd : WinActive("A"))
    targetDir := GetActiveExplorerPath(hwnd)
    if (targetDir == "") {
        ShowTip("⚠️ 无法识别当前资源管理器目录路径")
        return
    }
    Run("powershell.exe", targetDir)
}

/**
 * 功能 4：在当前目录下唤起 CMD
 */
Action_OpenCMD(targetHwnd := 0) {
    hwnd := targetHwnd ? targetHwnd : (g_TargetHwnd ? g_TargetHwnd : WinActive("A"))
    targetDir := GetActiveExplorerPath(hwnd)
    if (targetDir == "") {
        ShowTip("⚠️ 无法识别当前资源管理器目录路径")
        return
    }
    Run("cmd.exe", targetDir)
}


; ==============================================================================
; 5. 底层工具库（Utils）
; ==============================================================================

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
                ComCall(3, shellBrowser, "uint*", &thisTab := 0)
                if (thisTab != activeTab)
                    continue
            }

            path := w.Document.Folder.Self.Path
            if (path != "")
                return path
        }
    }

    ; 4. 容错备用：如果未匹配到标签页（例如未启用多标签的旧版本），返回该窗口的第一个有效路径
    for w in shell.Windows {
        try {
            if (w.hwnd == hwnd && w.Document.Folder.Self.Path != "")
                return w.Document.Folder.Self.Path
        }
    }

    return ""
}

/**
 * 统一气泡提示
 */
ShowTip(text, duration := -1500) {
    ToolTip text
    SetTimer () => ToolTip(), duration
}