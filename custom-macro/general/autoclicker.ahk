#Requires AutoHotkey v2.0
#SingleInstance Force
CoordMode("Mouse", "Screen")

#Include "..\_rm_api.ahk"

; ==============================================================================
; GENERAL AUTO-CLICKER (MAIN ACTIVE ROBLOX WINDOW ONLY)
; Press Alt + Left Click on the Main Roblox window to toggle auto-clicking.
; Automatically stops when switching away from the Main window.
; ==============================================================================
global clickIntervalMs := 10
global autoClickActive := false

#HotIf RM_IsMainActive()

#MaxThreadsPerHotkey 2
!LButton:: {
    global autoClickActive, clickIntervalMs
    if (autoClickActive) {
        autoClickActive := false
        return
    }

    mainHwnd := RM_GetMainHwnd()
    if (!mainHwnd || WinActive("A") != mainHwnd)
        return

    autoClickActive := true
    KeyWait("Alt", "T0.5")

    while autoClickActive {
        if (!RM_IsMainActive()) {
            autoClickActive := false
            break
        }
        Click()
        Sleep(clickIntervalMs)
    }
}
#MaxThreadsPerHotkey 1

#HotIf
