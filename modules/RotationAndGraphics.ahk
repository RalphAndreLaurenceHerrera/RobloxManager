; ==============================================================================
; F10 ROTATION, FARM ALT+TAB ROUTINE & ROBLOX GRAPHICS QUALITY SLIDER
; ==============================================================================

CenterMouseOnWindow(hwnd) {
    if (!hwnd || !WinExist(hwnd))
        return
    WinGetPos(&wx, &wy, &ww, &wh, hwnd)
    MouseMove(wx + (ww // 2), wy + (wh // 2), 0)
}

ReleaseStuckAlt() {
    if (GetKeyState("LAlt") && !GetKeyState("LAlt", "P"))
        Send("{Blind}{vkE8}{LAlt up}")
    if (GetKeyState("RAlt") && !GetKeyState("RAlt", "P"))
        Send("{Blind}{vkE8}{RAlt up}")
}

RotateToNextWindow() {
    global activeWindows, isSwapping, wasGroupFocused, lastRaisedFg, splitMode
    if (isSwapping || splitMode)
        return

    activeWindows := FilterValidWindows(activeWindows)

    robloxIndices := []
    for idx, item in activeWindows {
        if (item.type = "roblox")
            robloxIndices.Push(idx)
    }

    if (robloxIndices.Length < 2)
        return

    isSwapping := true
    UnlockCursor()

    try {
        firstIdx := robloxIndices[1]
        oldItem := activeWindows[firstIdx]
        oldMain := oldItem.hwnd
        runFarmAltTab := oldItem.farmAltTab

        ; Toggle F1 UI off on the outgoing Roblox window if its F1 box is checked
        if (WinExist(oldMain)) {
            CenterMouseOnWindow(oldMain)
            if (!WinActive(oldMain)) {
                WinActivate(oldMain)
                WinWaitActive(oldMain, , 0.25)
                ReleaseStuckAlt()
            }
            if (oldItem.type = "roblox" && oldItem.useF1 && WinActive(oldMain)) {
                Send("{F1}")
                Sleep(35)
            }
            oldItem.lastSwitchTick := A_TickCount
        }

        ; 1. Rotate outgoing Roblox window to end of Roblox list while preserving Lounge's slot
        outgoing := activeWindows.RemoveAt(firstIdx)
        activeWindows.Push(outgoing)
        ApplyLayout(true)

        ; Find new Main Roblox window
        newItem := ""
        for item in activeWindows {
            if (item.type = "roblox") {
                newItem := item
                break
            }
        }

        if (IsObject(newItem) && WinExist(newItem.hwnd)) {
            newMain := newItem.hwnd
            newItem.lastSwitchTick := A_TickCount
            WinActivate(newMain)
            newActive := WinWaitActive(newMain, , 0.3)
            ReleaseStuckAlt()
            if (newActive) {
                CenterMouseOnWindow(newMain)
                Sleep(35)
                if (newItem.type = "roblox" && newItem.useF1 && WinActive(newMain)) {
                    Send("{F1}")
                    Sleep(35)
                }
            }

            ; 2. Per-window Farm Routine: Hover outgoing window, Alt + (Tab * N), then re-center active window
            if (runFarmAltTab) {
                if (WinExist(oldMain)) {
                    CenterMouseOnWindow(oldMain)
                }
                Sleep(120)

                tabCount := activeWindows.Length
                Send("{Blind}{LAlt down}")
                try {
                    Sleep(60)
                    Loop tabCount {
                        Send("{Blind}{Tab}")
                        Sleep(65)
                    }
                } finally {
                    Send("{Blind}{vkE8}{LAlt up}")
                    ReleaseStuckAlt()
                }
                Sleep(60)

                if (WinExist(newMain)) {
                    if (!WinActive(newMain)) {
                        WinActivate(newMain)
                        WinWaitActive(newMain, , 0.3)
                        ReleaseStuckAlt()
                    }
                    CenterMouseOnWindow(newMain)
                }
            }

            UpdateWindowTimers(true)
            actualFg := WinActive("A")
            if (actualFg = newMain) {
                RaiseManagedGroup(newMain)
                lastRaisedFg := newMain
                wasGroupFocused := true
            } else if (actualFg && IsHwndInList(actualFg, activeWindows)) {
                RaiseManagedGroup(actualFg)
                lastRaisedFg := actualFg
                wasGroupFocused := true
            } else {
                lastRaisedFg := 0
                wasGroupFocused := false
            }
        }
    } finally {
        isSwapping := false
    }
}

; ==============================================================================
; ROBLOX GRAPHICS QUALITY (SHIFT+F10 x9 RESET -> F10 STEP-UP + XML SAVE)
; ==============================================================================
ReadSavedRobloxGraphicsLevel() {
    xmlPath := EnvGet("LocalAppData") "\Roblox\GlobalBasicSettings_13.xml"
    if FileExist(xmlPath) {
        try {
            content := FileRead(xmlPath, "UTF-8")
            if RegExMatch(content, '<int name="SavedQualityLevel">(\d+)</int>', &m) {
                lvl := Integer(m[1])
                return (lvl >= 1 && lvl <= 10) ? lvl : 1
            }
        }
    }
    return 1
}

WriteSavedRobloxGraphicsLevel(level) {
    xmlPath := EnvGet("LocalAppData") "\Roblox\GlobalBasicSettings_13.xml"
    if !FileExist(xmlPath)
        return
    try {
        content := FileRead(xmlPath, "UTF-8")
        content := RegExReplace(content, '<token name="GraphicsMode">\d+</token>', '<token name="GraphicsMode">1</token>')
        content := RegExReplace(content, '<int name="SavedQualityLevel">\d+</int>', '<int name="SavedQualityLevel">' level '</int>')
        f := FileOpen(xmlPath, "w", "UTF-8-RAW")
        f.Write(content)
        f.Close()
    }
}

ApplyRobloxGraphicsQuality(hwnd, targetLevel, writeXml := true) {
    global isSwapping, popGui, wasGroupFocused, currentMain
    if (!hwnd || !WinExist(hwnd))
        return

    targetLevel := Max(1, Min(10, Integer(targetLevel)))
    if (writeXml)
        WriteSavedRobloxGraphicsLevel(targetLevel)

    isSwapping := true
    try {
        WinActivate(hwnd)
        WinWaitActive(hwnd, , 0.3)
        ReleaseStuckAlt()
        if (!WinActive(hwnd))
            return
        Sleep(60)

        ; 1. Reset to lowest graphics (level 1 of 10): hold Shift and press F10 nine times
        Send("{Blind}{LShift down}")
        try {
            Sleep(30)
            Loop 9 {
                Send("{Blind}{F10}")
                Sleep(30)
            }
        } finally {
            Send("{Blind}{LShift up}")
        }
        Sleep(40)

        ; 2. Raise from level 1 to targetLevel using F10 (targetLevel - 1 times)
        Loop (targetLevel - 1) {
            Send("{F10}")
            Sleep(30)
        }
        Sleep(40)
    } finally {
        if (popHwnd := GetGuiHwnd(popGui)) {
            RaiseManagedGroup(currentMain ? currentMain : hwnd)
            WinActivate(popHwnd)
            wasGroupFocused := true
        }
        isSwapping := false
    }
}

CloseGfxPopup() {
    global gfxPopGui
    if IsObject(gfxPopGui) {
        try gfxPopGui.Destroy()
    }
    gfxPopGui := ""
}

; Opens a vertical click-or-drag slider (1..10) anchored to the clicked GFX button
OpenGfxSliderPopup(isInactiveList, idx, anchorBtn) {
    global activeWindows, inactiveWindows, popGui, gfxPopGui
    global CLR_CARD_NAVY, CLR_BG_INPUT, CLR_ACCENT, CLR_TEXT_MAIN

    CloseGfxPopup()
    if (!GetGuiHwnd(popGui) || !IsObject(anchorBtn))
        return

    list := isInactiveList ? inactiveWindows : activeWindows
    if (idx < 1 || idx > list.Length || list[idx].type != "roblox")
        return

    item := list[idx]
    WinGetPos(&px, &py, , , popGui.Hwnd)
    anchorBtn.lbl.GetPos(&cx, &cy, &cw, &ch)

    boxW := 34
    boxH := 136
    trackX := 13
    trackY := 24
    trackW := 8
    trackH := 98

    scrX := px + cx + ((cw - boxW) // 2)
    scrY := py + cy - boxH + ch

    newGfx := Gui("-Caption +ToolWindow", "RobloxGfxSliderPopup")
    newGfx.BackColor := CLR_CARD_NAVY
    newGfx.SetFont("s8 Bold c" CLR_TEXT_MAIN, "Segoe UI")
    newGfx.OnEvent("Close", (*) => CloseGfxPopup())

    ; Outer #315EFD border
    newGfx.AddText("x0 y0 w" boxW " h1 Background" CLR_ACCENT)
    newGfx.AddText("x0 y" (boxH - 1) " w" boxW " h1 Background" CLR_ACCENT)
    newGfx.AddText("x0 y0 w1 h" boxH " Background" CLR_ACCENT)
    newGfx.AddText("x" (boxW - 1) " y0 w1 h" boxH " Background" CLR_ACCENT)

    valLbl := newGfx.AddText("x2 y3 w" (boxW - 4) " h16 Center c" CLR_TEXT_MAIN, String(item.gfxLevel))

    ; Vertical track
    newGfx.AddText("x" (trackX - 1) " y" (trackY - 1) " w" (trackW + 2) " h" (trackH + 2) " Background" CLR_ACCENT)
    newGfx.AddText("x" trackX " y" trackY " w" trackW " h" trackH " Background" CLR_BG_INPUT)
    tFill := newGfx.AddText("x" trackX " y" trackY " w" trackW " h10 Background" CLR_ACCENT)
    thumb := newGfx.AddText("x" (trackX - 4) " y" trackY " w" (trackW + 8) " h5 Background" CLR_TEXT_MAIN)
    hitArea := newGfx.AddText("x2 y" (trackY - 4) " w" (boxW - 4) " h" (trackH + 8) " BackgroundTrans +0x100")

    UpdateVisual := (lvl) => (
        clamped := Max(1, Min(10, Integer(lvl))),
        ratio := (clamped - 1) / 9.0,
        fillH := Max(2, Round(ratio * trackH)),
        fillY := trackY + trackH - fillH,
        thumbY := Max(trackY, Min(trackY + trackH - 5, fillY - 2)),
        tFill.Move(, fillY, , fillH),
        thumb.Move(, thumbY),
        valLbl.Value := String(clamped)
    )

    UpdateVisual(item.gfxLevel)

    hitArea.OnEvent("Click", (*) => (
        HandleVerticalSliderDrag(gfxPopGui, trackY, trackH, UpdateVisual, (finalLvl) => (
            CloseGfxPopup(),
            item.gfxLevel := finalLvl,
            anchorBtn.SetText(finalLvl " ▼"),
            ApplyRobloxGraphicsQuality(item.hwnd, finalLvl)
        ))
    ))

    gfxPopGui := newGfx
    gfxPopGui.Show("x" scrX " y" scrY " w" boxW " h" boxH)
}

HandleVerticalSliderDrag(g, trackY, trackH, updateFn, commitFn) {
    if !GetGuiHwnd(g)
        return

    WinGetPos(, &gy, , , g.Hwnd)
    trackScreenY := gy + trackY

    CalcLevel := () => (
        MouseGetPos(, &my),
        rel := Max(0, Min(trackH, (trackScreenY + trackH) - my)),
        Round(1 + (rel / trackH) * 9)
    )

    curVal := CalcLevel()
    updateFn(curVal)

    while GetKeyState("LButton", "P") {
        nextVal := CalcLevel()
        if (nextVal != curVal) {
            curVal := nextVal
            updateFn(curVal)
        }
        Sleep(15)
    }

    commitFn(curVal)
}