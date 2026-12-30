; ==============================================================================
; CORE HELPERS, WINDOW LOOKUPS & CUSTOM TINTED BUTTONS
; ==============================================================================

; Safely returns a Gui object's HWND if its window still exists (visible or hidden), or 0 otherwise
GetGuiHwnd(g) {
    if (!IsObject(g))
        return 0
    try {
        hwnd := g.Hwnd
        return (hwnd && DllCall("IsWindow", "Ptr", hwnd, "Int")) ? hwnd : 0
    } catch {
        return 0
    }
}

; Keeps clicks on the floating sidebar dock buttons from activating them
OnNoActivateMouseDown(wParam, lParam, msg, hwnd) {
    global dockGui, botDockGui, exitGui
    dockHwnd := GetGuiHwnd(dockGui)
    botHwnd  := GetGuiHwnd(botDockGui)
    exitHwnd := GetGuiHwnd(exitGui)
    if (!dockHwnd && !botHwnd && !exitHwnd)
        return

    rootHwnd := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr") ; GA_ROOT = 2
    if ((dockHwnd && (hwnd = dockHwnd || rootHwnd = dockHwnd))
        || (botHwnd && (hwnd = botHwnd || rootHwnd = botHwnd))
        || (exitHwnd && (hwnd = exitHwnd || rootHwnd = exitHwnd))) {
        return 3 ; MA_NOACTIVATE
    }
}

; IPC handler for external custom macros (custom-macro\_rm_api.ahk)
OnMacroIpcMessage(wParam, lParam, msg, hwnd) {
    global currentMain
    if (wParam = 1) { ; RM_CMD_NEXT_WINDOW
        RotateToNextWindow()
        return 1
    }
    if (wParam = 2) { ; RM_CMD_GET_MAIN_HWND
        return currentMain ? currentMain : 0
    }
    return 0
}

LoadLayoutSettings() {
    global CONFIG_INI, splitMode, splitOrientation
    splitMode := (Integer(IniRead(CONFIG_INI, "Layout", "SplitMode", "0")) != 0)
    orient := IniRead(CONFIG_INI, "Layout", "SplitOrientation", "Horizontal")
    splitOrientation := (orient = "Vertical") ? "Vertical" : "Horizontal"
}

SaveLayoutSettings() {
    global CONFIG_INI, splitMode, splitOrientation
    IniWrite(splitMode ? 1 : 0, CONFIG_INI, "Layout", "SplitMode")
    IniWrite((splitOrientation = "Vertical") ? "Vertical" : "Horizontal", CONFIG_INI, "Layout", "SplitOrientation")
}

GetMacroKey(folder, fileName) {
    raw := folder "_" RegExReplace(fileName, "\.ahk$", "")
    key := RegExReplace(Trim(raw), "[^A-Za-z0-9_-]", "_")
    return (key != "") ? key : "macro"
}

ScanCustomMacros() {
    global CUSTOM_MACRO_DIR, CONFIG_INI, customMacros
    customMacros := []
    if !DirExist(CUSTOM_MACRO_DIR)
        return

    Loop Files, CUSTOM_MACRO_DIR "\*", "D" {
        folderName := A_LoopFileName
        if (SubStr(folderName, 1, 1) = "_")
            continue
        folderPath := A_LoopFileFullPath
        Loop Files, folderPath "\*.ahk", "F" {
            fileName := A_LoopFileName
            if (SubStr(fileName, 1, 1) = "_")
                continue
            key := GetMacroKey(folderName, fileName)
            enabled := (Integer(IniRead(CONFIG_INI, "CustomMacros", key, "0")) != 0)
            customMacros.Push({
                key: key,
                folder: folderName,
                name: RegExReplace(fileName, "\.ahk$", ""),
                path: A_LoopFileFullPath,
                enabled: enabled
            })
        }
    }
}

SaveMacroEnabled(macroObj) {
    global CONFIG_INI
    if !IsObject(macroObj)
        return
    IniWrite(macroObj.enabled ? 1 : 0, CONFIG_INI, "CustomMacros", macroObj.key)
}

IsMacroRunning(macroObj) {
    global runningMacros
    if (!IsObject(macroObj) || !runningMacros.Has(macroObj.key))
        return false
    pid := runningMacros[macroObj.key]
    if (pid && ProcessExist(pid))
        return true
    runningMacros.Delete(macroObj.key)
    return false
}

StartCustomMacro(macroObj) {
    global runningMacros
    if (!IsObject(macroObj) || !FileExist(macroObj.path))
        return false
    if (IsMacroRunning(macroObj))
        return true
    try {
        pid := 0
        Run('"' A_AhkPath '" "' macroObj.path '"', , , &pid)
        if (pid) {
            runningMacros[macroObj.key] := pid
            return true
        }
    }
    return false
}

StopCustomMacro(macroObj) {
    global runningMacros
    if (!IsObject(macroObj) || !runningMacros.Has(macroObj.key))
        return
    pid := runningMacros[macroObj.key]
    runningMacros.Delete(macroObj.key)
    if (pid && ProcessExist(pid)) {
        try {
            prev := DetectHiddenWindows(true)
            WinClose("ahk_pid " pid)
            DetectHiddenWindows(prev)
        }
        Sleep(100)
        if (ProcessExist(pid))
            try ProcessClose(pid)
    }
}

SyncRunningCustomMacros() {
    global customMacros
    for m in customMacros {
        if (m.enabled)
            StartCustomMacro(m)
        else
            StopCustomMacro(m)
    }
}

StopAllCustomMacros() {
    global runningMacros
    pids := []
    for k, pid in runningMacros
        pids.Push(pid)
    runningMacros := Map()
    for pid in pids {
        if (pid && ProcessExist(pid)) {
            try {
                prev := DetectHiddenWindows(true)
                WinClose("ahk_pid " pid)
                DetectHiddenWindows(prev)
            }
            if (ProcessExist(pid))
                try ProcessClose(pid)
        }
    }
}

MarkWindowSwitched(hwnd) {
    if (!hwnd)
        return
    item := GetWindowItemByHwnd(hwnd)
    if (IsObject(item) && item.type = "roblox")
        item.lastSwitchTick := A_TickCount
}

IsHwndInArray(hwnd, arr) {
    for h in arr {
        if (h = hwnd)
            return true
    }
    return false
}

IsHwndInList(hwnd, list) {
    for item in list {
        if (item.hwnd = hwnd)
            return true
    }
    return false
}

GetWindowItemByHwnd(hwnd) {
    global activeWindows, inactiveWindows
    for item in activeWindows {
        if (item.hwnd = hwnd)
            return item
    }
    for item in inactiveWindows {
        if (item.hwnd = hwnd)
            return item
    }
    return ""
}

GetWindowDisplayName(hwnd) {
    global activeWindows, inactiveWindows
    for item in activeWindows {
        if (item.hwnd = hwnd)
            return item.name
    }
    for item in inactiveWindows {
        if (item.hwnd = hwnd)
            return item.name
    }
    return "Window"
}

GetWindowPrefsKey(name) {
    key := RegExReplace(Trim(name), "[^A-Za-z0-9_-]", "_")
    return (key != "") ? key : "Window"
}

LoadWindowCheckboxPrefs(item) {
    global CONFIG_INI
    if (!IsObject(item) || item.type != "roblox")
        return
    k := GetWindowPrefsKey(item.name)
    item.farmAltTab := (Integer(IniRead(CONFIG_INI, "WindowPrefs", k "_AT", item.farmAltTab ? "1" : "0")) != 0)
    item.useF1      := (Integer(IniRead(CONFIG_INI, "WindowPrefs", k "_F1", item.useF1 ? "1" : "0")) != 0)
    item.autoCycle  := (Integer(IniRead(CONFIG_INI, "WindowPrefs", k "_Auto", item.autoCycle ? "1" : "0")) != 0)
}

SaveWindowCheckboxPrefs(item) {
    global CONFIG_INI
    if (!IsObject(item) || item.type != "roblox")
        return
    k := GetWindowPrefsKey(item.name)
    IniWrite(item.farmAltTab ? 1 : 0, CONFIG_INI, "WindowPrefs", k "_AT")
    IniWrite(item.useF1 ? 1 : 0, CONFIG_INI, "WindowPrefs", k "_F1")
    IniWrite(item.autoCycle ? 1 : 0, CONFIG_INI, "WindowPrefs", k "_Auto")
}

SaveAllWindowCheckboxPrefs(list) {
    for item in list
        SaveWindowCheckboxPrefs(item)
}

GetVirtualDesktopManager() {
    static vdm := ""
    static failed := false
    if (failed)
        return ""
    if IsObject(vdm)
        return vdm
    try {
        vdm := ComObject("{AA509086-5CA9-4C25-8F95-589D3C07B48A}", "{A5CD92FF-29BE-454C-8D04-d82879fb3f1b}")
        return vdm
    } catch {
        failed := true
        return ""
    }
}

IsWindowOnCurrentDesktop(hwnd) {
    if (!hwnd)
        return false
    vdm := GetVirtualDesktopManager()
    if IsObject(vdm) {
        onCurrent := 0
        try {
            hr := ComCall(3, vdm, "Ptr", hwnd, "Int*", &onCurrent)
            if (hr = 0)
                return (onCurrent != 0)
        }
    }
    ; Fallback: DWMWA_CLOAKED (14) — bit 0x2 (DWM_CLOAKED_SHELL) means window is on another virtual desktop
    cloaked := 0
    try {
        if (DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "UInt*", &cloaked, "UInt", 4) = 0)
            return ((cloaked & 0x2) = 0)
    }
    return true
}

IsAnyManagedRobloxOnCurrentDesktop() {
    global activeWindows
    for item in activeWindows {
        if (item.type = "roblox" && WinExist(item.hwnd) && IsWindowOnCurrentDesktop(item.hwnd))
            return true
    }
    return false
}

FilterValidWindows(list) {
    clean := []
    for item in list {
        if WinExist(item.hwnd)
            clean.Push(item)
    }
    return clean
}

CreateTintedButton(g, x, y, w, h, label, bgColor, borderColor, textColor, callback := "") {
    topB   := g.AddText("x" x " y" y " w" w " h1 Background" borderColor)
    botB   := g.AddText("x" x " y" (y + h - 1) " w" w " h1 Background" borderColor)
    leftB  := g.AddText("x" x " y" y " w1 h" h " Background" borderColor)
    rightB := g.AddText("x" (x + w - 1) " y" y " w1 h" h " Background" borderColor)

    lbl := g.AddText("x" (x + 1) " y" (y + 1) " w" (w - 2) " h" (h - 2) " Background" bgColor " c" textColor " Center +0x200", label)

    btnObj := {
        top: topB, bot: botB, left: leftB, right: rightB, lbl: lbl,
        h: h, bg: bgColor, border: borderColor, fg: textColor, enabled: true,
        callback: callback,
        SetText: (this, newLabel) => (this.lbl.Value := newLabel),
        SetColors: (this, newBg, newBorder, newFg) => (
            this.bg := newBg, this.border := newBorder, this.fg := newFg,
            this.lbl.Opt("Background" newBg " c" newFg),
            this.top.Opt("Background" newBorder),
            this.bot.Opt("Background" newBorder),
            this.left.Opt("Background" newBorder),
            this.right.Opt("Background" newBorder),
            this.lbl.Redraw()
        ),
        MoveY: (this, newY) => (
            this.top.Move(, newY),
            this.bot.Move(, newY + this.h - 1),
            this.left.Move(, newY),
            this.right.Move(, newY),
            this.lbl.Move(, newY + 1)
        ),
        SetVisible: (this, vis) => (
            this.top.Visible := vis,
            this.bot.Visible := vis,
            this.left.Visible := vis,
            this.right.Visible := vis,
            this.lbl.Visible := vis
        ),
        SetEnabled: (this, state) => (
            this.enabled := state,
            this.lbl.Opt("Background" (state ? this.bg : "0B0D15") " c" (state ? this.fg : "3D4663")),
            this.top.Opt("Background" (state ? this.border : "1A2138")),
            this.bot.Opt("Background" (state ? this.border : "1A2138")),
            this.left.Opt("Background" (state ? this.border : "1A2138")),
            this.right.Opt("Background" (state ? this.border : "1A2138")),
            this.lbl.Redraw()
        )
    }

    lbl.OnEvent("Click", (*) => (btnObj.enabled && HasMethod(btnObj.callback) ? (btnObj.callback)() : 0))
    return btnObj
}