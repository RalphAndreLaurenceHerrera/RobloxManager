#Requires AutoHotkey v2.0
#SingleInstance Force
CoordMode("Mouse", "Screen")

#Include "..\_rm_api.ahk"

; ==============================================================================
; GENERAL ANTI-DISCONNECT / AUTO-CYCLE (MAIN ACTIVE ROBLOX WINDOW ONLY)
; Periodically nudges the 3D camera using relative sizing inside the Main
; window, then calls RM_NextWindow() to switch to the next Roblox window.
; ==============================================================================
global cycleIntervalSec := 600 ; Seconds between anti-disconnect camera nudges (10 min)
global tiltRelY := 0.015       ; Relative vertical camera tilt (~1.5% of window height)
global lastCycleTick := A_TickCount

SetTimer(AntiDisconnectTick, 1000)

AntiDisconnectTick() {
    global cycleIntervalSec, lastCycleTick
    if ((A_TickCount - lastCycleTick) < (cycleIntervalSec * 1000))
        return

    ; Only act on the Main active Roblox window
    if (!RM_IsMainActive())
        return

    lastCycleTick := A_TickCount
    PerformRelativeCameraNudge()
    Sleep(100)
    RM_NextWindow()
}

PerformRelativeCameraNudge() {
    global tiltRelY
    if (!RM_GetMainRect(&wx, &wy, &ww, &wh))
        return

    deltaY := Max(6, Round(wh * tiltRelY))
    rButtonHeld := false
    try {
        ; Center cursor using relative coordinates inside the Main window
        RM_MoveRel(0.5, 0.5)
        Sleep(40)

        ; Hold Right-Click down
        DllCall("mouse_event", "UInt", 0x0008, "Int", 0, "Int", 0, "UInt", 0, "UPtr", 0)
        rButtonHeld := true
        Sleep(60)

        ; Tilt camera up and back down relative to window height
        DllCall("mouse_event", "UInt", 0x0001, "Int", 0, "Int", -deltaY, "UInt", 0, "UPtr", 0)
        Sleep(85)
        DllCall("mouse_event", "UInt", 0x0001, "Int", 0, "Int", deltaY, "UInt", 0, "UPtr", 0)
        Sleep(60)
    } finally {
        if (rButtonHeld) {
            DllCall("mouse_event", "UInt", 0x0010, "Int", 0, "Int", 0, "UInt", 0, "UPtr", 0)
            Sleep(35)
        }
        RM_MoveRel(0.5, 0.5)
    }
}
