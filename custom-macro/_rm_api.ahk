#Requires AutoHotkey v2.0

; ==============================================================================
; ROBLOX MANAGER CUSTOM MACRO API
; Include this file in any script under custom-macro\<category>\*.ahk:
;     #Include "..\_rm_api.ahk"
;
; Simple commands:
;   RM_NextWindow()            -> Rotates to the next Roblox window (like F10)
;   RM_GetMainHwnd()           -> Returns HWND of the current Main Roblox window
;   RM_IsMainActive()          -> Returns true if the Main Roblox window is active
;   RM_GetMainRect(&x,&y,&w,&h)-> Gets screen position/size of Main window
;   RM_RelToScreen(rx,ry,&sx,&sy) -> Converts relative 0..1 coords to screen px
;   RM_MoveRel(rx, ry)         -> Moves mouse inside Main (only if active)
;   RM_ClickRel(rx, ry)        -> Left-clicks inside Main (only if active)
; ==============================================================================

global RM_IPC_MSG := 0x5001 ; WM_APP + 0x1001
global RM_CMD_NEXT_WINDOW := 1
global RM_CMD_GET_MAIN_HWND := 2

RM_FindManagerHwnd() {
    prev := DetectHiddenWindows(true)
    try {
        return WinExist("RobloxManager.ahk ahk_class AutoHotkey")
    } finally {
        DetectHiddenWindows(prev)
    }
}

RM_NextWindow() {
    global RM_IPC_MSG, RM_CMD_NEXT_WINDOW
    mgrHwnd := RM_FindManagerHwnd()
    if (!mgrHwnd)
        return false
    try {
        SendMessage(RM_IPC_MSG, RM_CMD_NEXT_WINDOW, 0, , "ahk_id " mgrHwnd)
        return true
    } catch {
        return false
    }
}

RM_GetMainHwnd() {
    global RM_IPC_MSG, RM_CMD_GET_MAIN_HWND
    mgrHwnd := RM_FindManagerHwnd()
    if (!mgrHwnd)
        return WinActive("ahk_exe RobloxPlayerBeta.exe")
    try {
        hwnd := SendMessage(RM_IPC_MSG, RM_CMD_GET_MAIN_HWND, 0, , "ahk_id " mgrHwnd)
        return hwnd ? hwnd : 0
    } catch {
        return 0
    }
}

RM_IsMainActive() {
    mainHwnd := RM_GetMainHwnd()
    return (mainHwnd && WinActive("A") = mainHwnd) ? true : false
}

RM_GetMainRect(&x, &y, &w, &h) {
    x := 0, y := 0, w := 0, h := 0
    mainHwnd := RM_GetMainHwnd()
    if (!mainHwnd || !WinExist(mainHwnd))
        return false
    try {
        WinGetPos(&x, &y, &w, &h, mainHwnd)
        return (w > 0 && h > 0)
    } catch {
        return false
    }
}

RM_RelToScreen(rx, ry, &sx, &sy) {
    sx := 0, sy := 0
    if !RM_GetMainRect(&wx, &wy, &ww, &wh)
        return false
    sx := wx + Round(ww * rx)
    sy := wy + Round(wh * ry)
    return true
}

RM_MoveRel(rx, ry) {
    if (!RM_IsMainActive())
        return false
    if !RM_RelToScreen(rx, ry, &sx, &sy)
        return false
    DllCall("SetCursorPos", "Int", sx, "Int", sy)
    return true
}

RM_ClickRel(rx, ry) {
    if (!RM_MoveRel(rx, ry))
        return false
    Click()
    return true
}
