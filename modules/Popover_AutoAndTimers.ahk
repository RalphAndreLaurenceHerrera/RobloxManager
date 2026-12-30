; ==============================================================================
; TAB 4: AUTO CAMERA-NUDGE LOOP, SCREENSHOTS, DISCONNECT DETECTOR & TIMERS
; ==============================================================================
ManageDisconnectDib(shutdown := false) {
    static maxW := 520, maxH := 340
    static hMemDC := 0, hDib := 0, hOld := 0, pBits := 0, info := "", hooked := false

    if (shutdown) {
        if (hOld && hMemDC) {
            try DllCall("SelectObject", "Ptr", hMemDC, "Ptr", hOld, "Ptr")
            hOld := 0
        }
        if (hDib) {
            try DllCall("DeleteObject", "Ptr", hDib)
            hDib := 0
        }
        if (hMemDC) {
            try DllCall("DeleteDC", "Ptr", hMemDC)
            hMemDC := 0
        }
        pBits := 0
        info := ""
        return ""
    }

    if (!hooked) {
        OnExit((*) => ManageDisconnectDib(true))
        hooked := true
    }

    if IsObject(info)
        return info

    hMemDC := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    if (!hMemDC)
        return ""

    bmi := Buffer(40, 0)
    NumPut("UInt", 40, bmi, 0)
    NumPut("Int", maxW, bmi, 4)
    NumPut("Int", -maxH, bmi, 8) ; Top-down 32bpp BGRA
    NumPut("UShort", 1, bmi, 12)
    NumPut("UShort", 32, bmi, 14)

    tmpBits := 0
    hDib := DllCall("CreateDIBSection", "Ptr", hMemDC, "Ptr", bmi, "UInt", 0, "Ptr*", &tmpBits, "Ptr", 0, "UInt", 0, "Ptr")
    if (!hDib || !tmpBits) {
        DllCall("DeleteDC", "Ptr", hMemDC)
        hMemDC := 0
        hDib := 0
        return ""
    }

    hOld := DllCall("SelectObject", "Ptr", hMemDC, "Ptr", hDib, "Ptr")
    pBits := tmpBits
    info := {hdc: hMemDC, pBits: pBits, stride: maxW * 4, maxW: maxW, maxH: maxH}
    return info
}

SetAutoStatusText(msg) {
    global activeTab, popGui, popState
    if (activeTab = "auto" && GetGuiHwnd(popGui) && popState.HasOwnProp("statusLbl")) {
        try popState.statusLbl.Value := msg
    }
}

ManageGdiplus(shutdown := false) {
    static hGdip := 0, pToken := 0, hooked := false
    if (shutdown) {
        if (pToken) {
            try DllCall("gdiplus\GdiplusShutdown", "Ptr", pToken)
            pToken := 0
        }
        if (hGdip) {
            try DllCall("FreeLibrary", "Ptr", hGdip)
            hGdip := 0
        }
        return false
    }
    if (!hooked) {
        OnExit((*) => ManageGdiplus(true))
        hooked := true
    }
    if (pToken)
        return true
    if (!hGdip)
        hGdip := DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    if (!hGdip)
        return false
    si := Buffer(24, 0)
    NumPut("UInt", 1, si, 0)
    tmpTok := 0
    if (DllCall("gdiplus\GdiplusStartup", "Ptr*", &tmpTok, "Ptr", si, "Ptr", 0) != 0 || !tmpTok)
        return false
    pToken := tmpTok
    return true
}

WaitForHttpNonBlocking(http, timeoutMs := 10000) {
    deadline := A_TickCount + timeoutMs
    while (A_TickCount < deadline) {
        try {
            if http.WaitForResponse(0)
                return true
        } catch {
            return false
        }
        Sleep(60)
    }
    try http.Abort()
    return false
}

LoadTimerAndAutoSettings() {
    global CONFIG_INI, showWindowTimers, timerWhiteMaxMin, timerBlueMaxMin
    global autoScreenshotEnabled, autoDisconnectEnabled, resetXmlGfxOnInit
    global autoScreenshotIntervalMin, screenshotWebhookIdx, savedWebhooks
    global disconnectCooldownMin

    autoScreenshotEnabled     := (Integer(IniRead(CONFIG_INI, "TimerAndAuto", "AutoScreenshotEnabled", "0")) != 0)
    autoScreenshotIntervalMin := Max(0.1, Number(IniRead(CONFIG_INI, "TimerAndAuto", "ScreenshotIntervalMin", "15")))
    screenshotWebhookIdx      := Integer(IniRead(CONFIG_INI, "TimerAndAuto", "ScreenshotWebhookIdx", "1"))
    autoDisconnectEnabled     := (Integer(IniRead(CONFIG_INI, "TimerAndAuto", "AutoDisconnectEnabled", "0")) != 0)
    disconnectCooldownMin     := Max(0.1, Number(IniRead(CONFIG_INI, "TimerAndAuto", "DisconnectCooldownMin", "2")))
    showWindowTimers          := (Integer(IniRead(CONFIG_INI, "TimerAndAuto", "ShowTimers", "1")) != 0)
    timerWhiteMaxMin          := Max(0.1, Number(IniRead(CONFIG_INI, "TimerAndAuto", "WhiteMaxMin", "5")))
    timerBlueMaxMin           := Max(timerWhiteMaxMin + 0.1, Number(IniRead(CONFIG_INI, "TimerAndAuto", "BlueMaxMin", "10")))
    resetXmlGfxOnInit         := (Integer(IniRead(CONFIG_INI, "TimerAndAuto", "ResetGfxOnInit", "1")) != 0)

    if (savedWebhooks.Length = 0)
        screenshotWebhookIdx := 1
    else if (screenshotWebhookIdx < 1 || screenshotWebhookIdx > savedWebhooks.Length)
        screenshotWebhookIdx := 1
}

SaveTimerAndAutoSettings() {
    global CONFIG_INI, showWindowTimers, timerWhiteMaxMin, timerBlueMaxMin
    global autoScreenshotEnabled, autoDisconnectEnabled, resetXmlGfxOnInit
    global autoScreenshotIntervalMin, screenshotWebhookIdx, disconnectCooldownMin

    IniWrite(autoScreenshotEnabled ? 1 : 0, CONFIG_INI, "TimerAndAuto", "AutoScreenshotEnabled")
    IniWrite(autoScreenshotIntervalMin, CONFIG_INI, "TimerAndAuto", "ScreenshotIntervalMin")
    IniWrite(screenshotWebhookIdx, CONFIG_INI, "TimerAndAuto", "ScreenshotWebhookIdx")
    IniWrite(autoDisconnectEnabled ? 1 : 0, CONFIG_INI, "TimerAndAuto", "AutoDisconnectEnabled")
    IniWrite(disconnectCooldownMin, CONFIG_INI, "TimerAndAuto", "DisconnectCooldownMin")
    IniWrite(showWindowTimers ? 1 : 0, CONFIG_INI, "TimerAndAuto", "ShowTimers")
    IniWrite(timerWhiteMaxMin, CONFIG_INI, "TimerAndAuto", "WhiteMaxMin")
    IniWrite(timerBlueMaxMin, CONFIG_INI, "TimerAndAuto", "BlueMaxMin")
    IniWrite(resetXmlGfxOnInit ? 1 : 0, CONFIG_INI, "TimerAndAuto", "ResetGfxOnInit")
}

BuildAutoAndTimersPopover() {
    global autoScreenshotEnabled, autoScreenshotIntervalMin, screenshotWebhookIdx, savedWebhooks
    global autoDisconnectEnabled, disconnectCooldownMin
    global showWindowTimers, timerWhiteMaxMin, timerBlueMaxMin
    global popGui, popState, isBuildingPopover, currentMain
    global CLR_CARD_NAVY, CLR_BG_INPUT, CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, CLR_TEXT_MUTED
    global CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT

    prevBuild := isBuildingPopover
    isBuildingPopover := true
    try {
        CloseGfxPopup()
        OnMessage(0x0100, OnChatKeyDown, 0)
        oldPop := popGui

        if (savedWebhooks.Length = 0)
            screenshotWebhookIdx := 1
        else if (screenshotWebhookIdx < 1 || screenshotWebhookIdx > savedWebhooks.Length)
            screenshotWebhookIdx := 1

        GetSidebarPopoverGeometry(&popX, &popW, &anchorBottomY)
        totalH := 424
        popY := anchorBottomY - totalH

        newPop := Gui("-Caption", "RobloxAutoAndTimersPopover")
        newPop.BackColor := CLR_CARD_NAVY
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN, "Segoe UI")
        newPop.OnEvent("Close", (*) => CloseSidebarPopover())

        ; Outer #315EFD border
        newPop.AddText("x0 y0 w" popW " h1 Background" CLR_ACCENT)
        newPop.AddText("x0 y" (totalH - 1) " w" popW " h1 Background" CLR_ACCENT)
        newPop.AddText("x0 y0 w1 h" totalH " Background" CLR_ACCENT)
        newPop.AddText("x" (popW - 1) " y0 w1 h" totalH " Background" CLR_ACCENT)

        ; Header + Close Button
        newPop.SetFont("s8 Bold c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y8 w" (popW - 48) " h18 +0x200", "SCREENSHOTS, DISCONNECT & TIMERS")
        btnClose := CreateTintedButton(newPop, popW - 34, 6, 22, 20, "✕", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, (*) => CloseActivePopoverAndFocusMain())
        btnClose.lbl.SetFont("s8 Bold")

        ; ----------------------------------------------------------------------
        ; SECTION 1: AUTO FULL-SCREEN SCREENSHOT & DISCORD WEBHOOK
        ; ----------------------------------------------------------------------
        newPop.SetFont("s8 Bold c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y32 w" (popW - 24) " h16", "AUTO DISCORD SCREENSHOT & ALERTS")

        newPop.SetFont("s9 Bold c" CLR_TEXT_MAIN)
        chkShot := newPop.AddCheckBox("x12 y50 w" (popW - 24) " h22 Checked" (autoScreenshotEnabled ? 1 : 0), " Send Full-Screen Screenshot to Discord")

        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y78 w110 h22 +0x200", "Interval (minutes):")
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)
        edtShotMin := newPop.AddEdit("x126 y78 w64 h22 Center Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, FormatCleanMinutes(autoScreenshotIntervalMin))

        btnSnapNow := CreateTintedButton(newPop, popW - 86, 78, 74, 22, "Snap Now", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => (
            ApplyAutoAndTimerInputs(chkShot, edtShotMin, ddShotWh, chkDisc, edtDiscCd, chkTimers, edtWhite, edtBlue, statusLbl, false),
            SetTimer(() => SendAutoScreenshotToDiscord(true), -30)
        ))
        btnSnapNow.lbl.SetFont("s8 Bold")

        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y106 w62 h23 +0x200", "Webhook:")

        whItems := []
        for wh in savedWebhooks {
            tag := (wh.username != "") ? (" (" wh.username ")") : ""
            whItems.Push(wh.label . tag)
        }
        if (whItems.Length = 0)
            whItems.Push("No webhooks saved (add in 💬)")

        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)
        ddShotWh := newPop.AddDropDownList("x78 y106 w" (popW - 90) " Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, whItems)
        ddShotWh.Choose(savedWebhooks.Length > 0 ? screenshotWebhookIdx : 1)
        ddShotWh.OnEvent("Change", (ctrl, *) => (
            savedWebhooks.Length > 0 ? (
                screenshotWebhookIdx := ctrl.Value,
                SaveTimerAndAutoSettings(),
                SetAutoStatusText("Alert/Snap webhook: " savedWebhooks[screenshotWebhookIdx].label)
            ) : 0
        ))

        ; Divider 1
        newPop.AddText("x12 y138 w" (popW - 24) " h1 Background" CLR_ACCENT)

        ; ----------------------------------------------------------------------
        ; SECTION 2: AUTO DISCONNECT DETECTOR & RECONNECT
        ; ----------------------------------------------------------------------
        newPop.SetFont("s8 Bold c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y146 w" (popW - 24) " h16", "AUTO DISCONNECT DETECTOR")

        newPop.SetFont("s9 Bold c" CLR_TEXT_MAIN)
        chkDisc := newPop.AddCheckBox("x12 y166 w" (popW - 24) " h22 Checked" (autoDisconnectEnabled ? 1 : 0), " Auto-Detect Disconnect, Alert & Reconnect")

        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y194 w126 h22 +0x200", "Alert cooldown (min):")
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)
        edtDiscCd := newPop.AddEdit("x142 y194 w56 h22 Center Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, FormatCleanMinutes(disconnectCooldownMin))

        btnTestDisc := CreateTintedButton(newPop, popW - 86, 194, 74, 22, "Test Scan", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => (
            ApplyAutoAndTimerInputs(chkShot, edtShotMin, ddShotWh, chkDisc, edtDiscCd, chkTimers, edtWhite, edtBlue, statusLbl, false),
            SetTimer(() => CheckAndHandleDisconnects(true), -30)
        ))
        btnTestDisc.lbl.SetFont("s8 Bold")

        ; Divider 2
        newPop.AddText("x12 y224 w" (popW - 24) " h1 Background" CLR_ACCENT)

        ; ----------------------------------------------------------------------
        ; SECTION 3: TOP-RIGHT TIMER DISPLAY & COLOR THRESHOLDS (MINUTES)
        ; ----------------------------------------------------------------------
        newPop.SetFont("s8 Bold c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y232 w" (popW - 24) " h16", "TOP-RIGHT TIMER BADGE SETTINGS")

        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)
        chkTimers := newPop.AddCheckBox("x12 y252 w" (popW - 24) " h22 Checked" (showWindowTimers ? 1 : 0), " Show Top-Right Timers on Roblox Windows")
        chkTimers.OnEvent("Click", (ctrl, *) => (
            showWindowTimers := (ctrl.Value = 1),
            SaveTimerAndAutoSettings(),
            RefreshTimerVisibilityImmediate()
        ))

        ; White Threshold Row
        newPop.SetFont("s8 Bold cFFFFFF")
        newPop.AddText("x12 y280 w62 h22 +0x200", "● White:")
        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x76 y280 w68 h22 +0x200", "Less than")
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)
        edtWhite := newPop.AddEdit("x146 y280 w56 h22 Center Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, FormatCleanMinutes(timerWhiteMaxMin))
        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x208 y280 w50 h22 +0x200", "min")

        ; Blue Threshold Row
        newPop.SetFont("s8 Bold c4D8BFF")
        newPop.AddText("x12 y308 w62 h22 +0x200", "● Blue:")
        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x76 y308 w68 h22 +0x200", "Less than")
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)
        edtBlue := newPop.AddEdit("x146 y308 w56 h22 Center Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, FormatCleanMinutes(timerBlueMaxMin))
        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x208 y308 w50 h22 +0x200", "min")

        ; Red Info Row
        newPop.SetFont("s8 Bold cFF4D4D")
        newPop.AddText("x12 y336 w62 h20 +0x200", "● Red:")
        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x76 y336 w" (popW - 88) " h20 +0x200", "At or above the Blue minute limit")

        ; Status + Save Button
        statusLbl := newPop.AddText("x12 y360 w" (popW - 24) " h18 c" CLR_TEXT_MUTED, BuildAutoStatusSummary())

        chkShot.OnEvent("Click", (*) => (
            ApplyAutoAndTimerInputs(chkShot, edtShotMin, ddShotWh, chkDisc, edtDiscCd, chkTimers, edtWhite, edtBlue, statusLbl, true)
        ))
        chkDisc.OnEvent("Click", (*) => (
            ApplyAutoAndTimerInputs(chkShot, edtShotMin, ddShotWh, chkDisc, edtDiscCd, chkTimers, edtWhite, edtBlue, statusLbl, true)
        ))

        btnSave := CreateTintedButton(newPop, 12, 386, popW - 24, 28, "SAVE SETTINGS", CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, (*) => (
            ApplyAutoAndTimerInputs(chkShot, edtShotMin, ddShotWh, chkDisc, edtDiscCd, chkTimers, edtWhite, edtBlue, statusLbl, true),
            CloseActivePopoverAndFocusMain()
        ))
        btnSave.lbl.SetFont("s8 Bold")

        popState := {statusLbl: statusLbl, chkShot: chkShot, chkDisc: chkDisc}
        popGui := newPop
        popGui.Show("x" popX " y" popY " w" popW " h" totalH)
        if (currentMain && WinExist(currentMain))
            RaiseManagedGroup(currentMain)
        if IsObject(oldPop) {
            try oldPop.Destroy()
        }
    } finally {
        isBuildingPopover := prevBuild
    }
}

BuildAutoStatusSummary() {
    global autoScreenshotEnabled, autoScreenshotIntervalMin, autoDisconnectEnabled
    shotPart := autoScreenshotEnabled ? ("Snap:" FormatCleanMinutes(autoScreenshotIntervalMin) "m") : "Snap:Off"
    discPart := autoDisconnectEnabled ? "DC:On" : "DC:Off"
    return "Status: " shotPart " | " discPart
}

FormatCleanMinutes(val) {
    return (val = Integer(val)) ? String(Integer(val)) : RTrim(RTrim(Format("{:.2f}", val), "0"), ".")
}

ApplyAutoAndTimerInputs(chkShot, edtShotMin, ddShotWh, chkDisc, edtDiscCd, chkTimers, edtWhite, edtBlue, statusLbl, showSavedMsg := true) {
    global autoScreenshotEnabled, autoScreenshotIntervalMin, screenshotWebhookIdx, savedWebhooks, lastScreenshotTick
    global autoDisconnectEnabled, disconnectCooldownMin
    global showWindowTimers, timerWhiteMaxMin, timerBlueMaxMin

    sMin := IsNumber(Trim(edtShotMin.Value)) ? Number(Trim(edtShotMin.Value)) : autoScreenshotIntervalMin
    dMin := IsNumber(Trim(edtDiscCd.Value)) ? Number(Trim(edtDiscCd.Value)) : disconnectCooldownMin
    wMin := IsNumber(Trim(edtWhite.Value)) ? Number(Trim(edtWhite.Value)) : timerWhiteMaxMin
    bMin := IsNumber(Trim(edtBlue.Value)) ? Number(Trim(edtBlue.Value)) : timerBlueMaxMin

    sMin := Max(0.1, sMin)
    dMin := Max(0.1, dMin)
    wMin := Max(0.1, wMin)
    bMin := Max(wMin + 0.1, bMin)

    edtShotMin.Value := FormatCleanMinutes(sMin)
    edtDiscCd.Value  := FormatCleanMinutes(dMin)
    edtWhite.Value   := FormatCleanMinutes(wMin)
    edtBlue.Value    := FormatCleanMinutes(bMin)

    wasShotEnabled := autoScreenshotEnabled
    autoScreenshotEnabled     := (chkShot.Value = 1)
    autoScreenshotIntervalMin := sMin
    autoDisconnectEnabled     := (chkDisc.Value = 1)
    disconnectCooldownMin     := dMin
    showWindowTimers          := (chkTimers.Value = 1)
    timerWhiteMaxMin          := wMin
    timerBlueMaxMin           := bMin

    if (savedWebhooks.Length > 0 && ddShotWh.Value >= 1 && ddShotWh.Value <= savedWebhooks.Length)
        screenshotWebhookIdx := ddShotWh.Value

    if (!wasShotEnabled && autoScreenshotEnabled)
        lastScreenshotTick := A_TickCount

    SaveTimerAndAutoSettings()
    RefreshTimerVisibilityImmediate()

    if (showSavedMsg && IsObject(statusLbl)) {
        try statusLbl.Value := "Saved — " SubStr(BuildAutoStatusSummary(), 9)
    }
}

RefreshTimerVisibilityImmediate() {
    global timerPool, showWindowTimers, labelsVisible
    for entry in timerPool {
        if (!GetGuiHwnd(entry.gui))
            continue
        if (showWindowTimers && labelsVisible)
            entry.gui.Show("NoActivate")
        else
            entry.gui.Hide()
    }
    if (showWindowTimers)
        UpdateWindowTimers(true)
}

; ==============================================================================
; AUTO DISCONNECT DETECTOR, DISCORD ALERT & IN-PLACE RECONNECT
; ==============================================================================
DisconnectMonitorTick() {
    global autoDisconnectEnabled, disconnectChecking, isSwapping
    global isBuildingPopover, screenshotSending, activeTab

    if (!autoDisconnectEnabled || disconnectChecking || isSwapping || isBuildingPopover || screenshotSending)
        return
    if (activeTab = "edit" || activeTab = "macros" || activeTab = "chat")
        return

    CheckAndHandleDisconnects(false)
}

CheckAndHandleDisconnects(isManualTest := false) {
    static rrIdx := 1
    global disconnectChecking, activeWindows, isSwapping, splitMode
    global disconnectCooldownMin, lastDisconnectAlertTick, savedWebhooks
    global wasGroupFocused, lastRaisedFg

    if (disconnectChecking)
        return

    disconnectChecking := true
    try {
        activeWindows := FilterValidWindows(activeWindows)
        robloxItems := []
        for item in activeWindows {
            if (item.type = "roblox" && WinExist(item.hwnd))
                robloxItems.Push(item)
        }

        if (robloxItems.Length = 0)
            return

        ; Check 1 window per background tick (round-robin) so F10 and the GUI never stall
        targets := []
        if (isManualTest) {
            targets := robloxItems
        } else {
            if (rrIdx > robloxItems.Length)
                rrIdx := 1
            targets.Push(robloxItems[rrIdx])
            rrIdx += 1
        }

        disconnectedList := []
        for item in targets {
            bx := 0, by := 0
            if DetectDisconnectButtonInWindow(item.hwnd, &bx, &by)
                disconnectedList.Push({item: item, bx: bx, by: by})
        }

        if (disconnectedList.Length = 0) {
            if (isManualTest)
                SetAutoStatusText("Test Scan: All active Roblox windows look connected.")
            return
        }

        namesStr := ""
        for idx, entry in disconnectedList
            namesStr .= (idx > 1 ? ", " : "") . entry.item.name

        origFg := WinExist("A")
        origMainItem := GetMainRobloxItem()
        origMainHwnd := IsObject(origMainItem) ? origMainItem.hwnd : 0

        cooldownMs := Round(disconnectCooldownMin * 60000)
        if (savedWebhooks.Length > 0 && (isManualTest || lastDisconnectAlertTick = 0 || (A_TickCount - lastDisconnectAlertTick) >= cooldownMs)) {
            lastDisconnectAlertTick := A_TickCount
            SendDisconnectAlertToDiscord(namesStr)
        }

        prevSwap := isSwapping
        isSwapping := true
        try {
            for entry in disconnectedList {
                hwnd := entry.item.hwnd
                if (!WinExist(hwnd))
                    continue

                bx := entry.bx, by := entry.by
                if !DetectDisconnectButtonInWindow(hwnd, &bx, &by)
                    continue

                WinActivate(hwnd)
                Sleep(45)
                DllCall("SetCursorPos", "Int", bx, "Int", by)
                Sleep(35)
                Click()
                Sleep(90)

                entry.item.lastSwitchTick := A_TickCount
            }
            UpdateWindowTimers(true)

            returnHwnd := (!splitMode && origMainHwnd && WinExist(origMainHwnd)) ? origMainHwnd : origFg
            if (returnHwnd && WinExist(returnHwnd)) {
                WinActivate(returnHwnd)
                Sleep(40)
                CenterMouseOnWindow(returnHwnd)
                RaiseManagedGroup(returnHwnd)
                lastRaisedFg := returnHwnd
                wasGroupFocused := true
            }
        } finally {
            isSwapping := prevSwap
        }

        SetAutoStatusText("Reconnected: " namesStr " (" FormatTime(, "HH:mm:ss") ")")
    } finally {
        disconnectChecking := false
    }
}

DetectDisconnectButtonInWindow(hwnd, &outScreenX, &outScreenY) {
    static topOffsets := [-45, -20, 0, 20, 45]
    outScreenX := 0
    outScreenY := 0

    if (!hwnd || !WinExist(hwnd))
        return false

    try WinGetPos(&wx, &wy, &ww, &wh, hwnd)
    catch
        return false

    if (ww < 140 || wh < 90 || wx < -30000 || wy < -30000)
        return false

    dib := ManageDisconnectDib(false)
    if !IsObject(dib)
        return false

    capW := Min(ww, dib.maxW)
    capH := Min(wh, dib.maxH)
    capX := wx + ((ww - capW) // 2)
    capY := wy + ((wh - capH) // 2)

    hScreenDC := DllCall("GetDC", "Ptr", 0, "Ptr")
    if (!hScreenDC)
        return false

    bltOk := false
    try {
        bltOk := DllCall("BitBlt", "Ptr", dib.hdc, "Int", 0, "Int", 0, "Int", capW, "Int", capH, "Ptr", hScreenDC, "Int", capX, "Int", capY, "UInt", 0x00CC0020)
    } finally {
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hScreenDC)
    }

    if (!bltOk)
        return false

    DllCall("gdi32\GdiFlush") ; Ensure BitBlt writes finish before CPU pixel reads

    pBits := dib.pBits
    stride := dib.stride
    midX := capW // 2
    midY := capH // 2
    minRunW := Max(30, Round(capW * 0.14))

    firstRow := -1
    lastRow := -1
    sumLeft := 0
    sumRight := 0
    rowCount := 0

    yStart := midY + 6
    yEnd := capH - 3
    xStart := midX + 2
    xEnd := capW - 4

    ; Stride (y+=2, x+=3) + single UInt read reduces interpreter work by ~18x
    y := yStart
    while (y <= yEnd) {
        rowOff := y * stride
        bestRunW := 0
        bestL := 0
        bestR := 0
        curL := -1

        x := xStart
        while (x <= xEnd) {
            rgb := NumGet(pBits, rowOff + (x * 4), "UInt")
            if (((rgb & 0xFF) >= 245) && (((rgb >> 8) & 0xFF) >= 245) && (((rgb >> 16) & 0xFF) >= 245)) {
                if (curL = -1)
                    curL := x
                runW := (x - curL) + 1
                if (runW > bestRunW) {
                    bestRunW := runW
                    bestL := curL
                    bestR := x
                }
            } else {
                curL := -1
            }
            x += 3
        }

        if (bestRunW >= minRunW) {
            if (firstRow = -1)
                firstRow := y
            lastRow := y
            sumLeft += bestL
            sumRight += bestR
            rowCount += 1
        } else if (firstRow != -1) {
            break
        }
        y += 2
    }

    btnH := (firstRow != -1) ? (lastRow - firstRow + 1) : 0
    if (rowCount >= 5 && btnH >= 9 && btnH <= 58) {
        btnCenterX := Round(((sumLeft + sumRight) / 2.0) / rowCount)
        btnCenterY := (firstRow + lastRow) // 2

        aboveY := Max(2, firstRow - 10)
        leftBtnX := Max(4, midX - Max(25, Round((btnCenterX - midX) * 0.85)))
        topModalY := Max(4, firstRow - Round(capH * 0.45))

        hasAboveGrey := IsModalGreyPixel(pBits, stride, capW, capH, btnCenterX, aboveY)
        hasLeftGrey  := IsModalGreyPixel(pBits, stride, capW, capH, leftBtnX, btnCenterY)

        topGreyHits := 0
        for dx in topOffsets {
            if IsModalGreyPixel(pBits, stride, capW, capH, midX + dx, topModalY)
                topGreyHits += 1
        }

        if (hasAboveGrey && hasLeftGrey && topGreyHits >= 2) {
            outScreenX := capX + btnCenterX
            outScreenY := capY + btnCenterY
            return true
        }
    }

    return false
}

IsModalGreyPixel(pBits, stride, capW, capH, x, y) {
    if (x < 0 || x >= capW || y < 0 || y >= capH)
        return false
    rgb := NumGet(pBits, (y * stride) + (x * 4), "UInt")
    b := rgb & 0xFF
    g := (rgb >> 8) & 0xFF
    r := (rgb >> 16) & 0xFF
    return (Abs(r - 57) <= 8 && Abs(g - 59) <= 8 && Abs(b - 61) <= 8)
}

SendDisconnectAlertToDiscord(windowNames) {
    global savedWebhooks, screenshotWebhookIdx, screenshotSending, chatHistory

    if (screenshotSending || savedWebhooks.Length = 0)
        return

    if (screenshotWebhookIdx < 1 || screenshotWebhookIdx > savedWebhooks.Length)
        screenshotWebhookIdx := 1

    wh := savedWebhooks[screenshotWebhookIdx]
    if !RegExMatch(Trim(wh.url), "^https?://")
        return

    screenshotSending := true
    tmpPng := A_Temp "\roblox_mgr_dc_" A_TickCount ".png"
    stamp := FormatTime(, "yyyy-MM-dd HH:mm:ss")
    caption := "🚨 Disconnect Detected on **" windowNames "** — clicking Reconnect (" stamp ")"

    try {
        if !CaptureFullScreenToPng(tmpPng)
            return

        payloadJson := '{"content":"' EscapeJsonString(caption) '"'
        if (wh.username != "")
            payloadJson .= ',"username":"' EscapeJsonString(wh.username) '"'
        payloadJson .= '}'

        boundary := "----AHKRobloxMgrBoundary" A_TickCount
        bodyArr := BuildMultipartPngBody(boundary, payloadJson, tmpPng, "disconnect_" FormatTime(, "yyyyMMdd_HHmmss") ".png")
        if !IsObject(bodyArr)
            return

        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.Open("POST", Trim(wh.url), true)
        http.SetRequestHeader("Content-Type", "multipart/form-data; boundary=" boundary)
        http.Send(bodyArr)

        if !WaitForHttpNonBlocking(http, 10000)
            statusText := "Timed out"
        else {
            code := http.Status
            statusText := (code >= 200 && code < 300) ? "✓ Alerted" : ("Error " code)
        }

        chatHistory.Push({time: FormatTime(, "HH:mm"), target: wh.label, text: "[Disconnect: " windowNames "] " stamp, status: statusText})
        if (chatHistory.Length > 30)
            chatHistory.RemoveAt(1)
    } catch {
        ; Ignore transient webhook errors during reconnect recovery
    } finally {
        try FileDelete(tmpPng)
        screenshotSending := false
    }
}

; ==============================================================================
; AUTO FULL-SCREEN SCREENSHOT ENGINE (NATIVE GDI+ PNG + DISCORD MULTIPART)
; ==============================================================================
AutoScreenshotTick() {
    global autoScreenshotEnabled, autoScreenshotIntervalMin, lastScreenshotTick, screenshotSending
    global isSwapping, disconnectChecking, savedWebhooks

    if (!autoScreenshotEnabled || screenshotSending || isSwapping || disconnectChecking)
        return
    if (savedWebhooks.Length = 0)
        return

    if (lastScreenshotTick = 0) {
        lastScreenshotTick := A_TickCount
        return
    }

    intervalMs := Round(autoScreenshotIntervalMin * 60000)
    if ((A_TickCount - lastScreenshotTick) >= intervalMs) {
        lastScreenshotTick := A_TickCount
        SendAutoScreenshotToDiscord(false)
    }
}

SendAutoScreenshotToDiscord(isManual := false) {
    global savedWebhooks, screenshotWebhookIdx, screenshotSending, lastScreenshotTick, chatHistory

    if (screenshotSending)
        return

    if (savedWebhooks.Length = 0) {
        SetAutoStatusText("No webhook saved — add one in 💬 first.")
        return
    }

    if (screenshotWebhookIdx < 1 || screenshotWebhookIdx > savedWebhooks.Length)
        screenshotWebhookIdx := 1

    wh := savedWebhooks[screenshotWebhookIdx]
    if !RegExMatch(Trim(wh.url), "^https?://") {
        SetAutoStatusText("Invalid Webhook URL — edit it in 💬.")
        return
    }

    screenshotSending := true
    lastScreenshotTick := A_TickCount
    SetAutoStatusText("Capturing & sending to " wh.label "...")

    tmpPng := A_Temp "\roblox_mgr_snap_" A_TickCount ".png"
    stamp := FormatTime(, "yyyy-MM-dd HH:mm:ss")
    caption := "📸 Screen Capture — " stamp

    try {
        if !CaptureFullScreenToPng(tmpPng) {
            SetAutoStatusText("Screenshot capture failed.")
            return
        }

        payloadJson := '{"content":"' EscapeJsonString(caption) '"'
        if (wh.username != "")
            payloadJson .= ',"username":"' EscapeJsonString(wh.username) '"'
        payloadJson .= '}'

        boundary := "----AHKRobloxMgrBoundary" A_TickCount
        bodyArr := BuildMultipartPngBody(boundary, payloadJson, tmpPng, "screenshot_" FormatTime(, "yyyyMMdd_HHmmss") ".png")
        if !IsObject(bodyArr) {
            SetAutoStatusText("Failed to encode PNG payload.")
            return
        }

        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.Open("POST", Trim(wh.url), true)
        http.SetRequestHeader("Content-Type", "multipart/form-data; boundary=" boundary)
        http.Send(bodyArr)

        if !WaitForHttpNonBlocking(http, 10000) {
            statusText := "Timed out"
            uiMsg := "Screenshot timed out (" FormatTime(, "HH:mm:ss") ")."
        } else {
            code := http.Status
            if (code >= 200 && code < 300) {
                statusText := "✓ Sent"
                uiMsg := "Screenshot sent to " wh.label " (" FormatTime(, "HH:mm:ss") ")."
            } else {
                statusText := "Error " code
                uiMsg := "Discord returned HTTP " code "."
            }
        }

        SetAutoStatusText(uiMsg)
        chatHistory.Push({time: FormatTime(, "HH:mm"), target: wh.label, text: "[Screenshot] " stamp, status: statusText})
        if (chatHistory.Length > 30)
            chatHistory.RemoveAt(1)
    } catch as err {
        SetAutoStatusText("Screenshot error: " SubStr(err.Message, 1, 42))
    } finally {
        try FileDelete(tmpPng)
        screenshotSending := false
    }
}

CaptureFullScreenToPng(outPath) {
    ; Initialize GDI+ once and keep gdiplus.dll loaded until script exit
    if !ManageGdiplus(false)
        return false

    hScreenDC := 0
    hMemDC := 0
    hBitmap := 0
    hOldObj := 0
    pBitmap := 0
    ok := false

    try {
        scrX := SysGet(76) ; SM_XVIRTUALSCREEN
        scrY := SysGet(77) ; SM_YVIRTUALSCREEN
        scrW := SysGet(78) ; SM_CXVIRTUALSCREEN
        scrH := SysGet(79) ; SM_CYVIRTUALSCREEN
        if (scrW <= 0 || scrH <= 0) {
            scrX := 0, scrY := 0, scrW := A_ScreenWidth, scrH := A_ScreenHeight
        }

        hScreenDC := DllCall("GetDC", "Ptr", 0, "Ptr")
        if (!hScreenDC)
            return false

        hMemDC := DllCall("CreateCompatibleDC", "Ptr", hScreenDC, "Ptr")
        hBitmap := DllCall("CreateCompatibleBitmap", "Ptr", hScreenDC, "Int", scrW, "Int", scrH, "Ptr")
        if (!hMemDC || !hBitmap)
            return false

        hOldObj := DllCall("SelectObject", "Ptr", hMemDC, "Ptr", hBitmap, "Ptr")

        if !DllCall("BitBlt", "Ptr", hMemDC, "Int", 0, "Int", 0, "Int", scrW, "Int", scrH, "Ptr", hScreenDC, "Int", scrX, "Int", scrY, "UInt", 0x40CC0020)
            return false

        DllCall("SelectObject", "Ptr", hMemDC, "Ptr", hOldObj, "Ptr")
        hOldObj := 0

        res := DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", hBitmap, "Ptr", 0, "Ptr*", &pBitmap)

        ; Free GDI bitmap and DCs immediately BEFORE PNG compression
        DllCall("DeleteObject", "Ptr", hBitmap)
        hBitmap := 0
        DllCall("DeleteDC", "Ptr", hMemDC)
        hMemDC := 0
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hScreenDC)
        hScreenDC := 0

        if (res = 0 && pBitmap) {
            clsidPng := Buffer(16, 0)
            DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsidPng)
            if (DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pBitmap, "WStr", outPath, "Ptr", clsidPng, "Ptr", 0) = 0)
                ok := FileExist(outPath) ? true : false
        }
    } finally {
        if (pBitmap)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        if (hOldObj && hMemDC)
            DllCall("SelectObject", "Ptr", hMemDC, "Ptr", hOldObj, "Ptr")
        if (hBitmap)
            DllCall("DeleteObject", "Ptr", hBitmap)
        if (hMemDC)
            DllCall("DeleteDC", "Ptr", hMemDC)
        if (hScreenDC)
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hScreenDC)
    }

    return ok
}

BuildMultipartPngBody(boundary, payloadJson, filePath, uploadFileName) {
    if !FileExist(filePath)
        return ""

    f := ""
    try {
        f := FileOpen(filePath, "r")
        if !IsObject(f)
            return ""
        fileSize := f.Length
        if (fileSize <= 0)
            return ""

        crlf := "`r`n"
        headStr := "--" boundary crlf
            . 'Content-Disposition: form-data; name="payload_json"' crlf
            . "Content-Type: application/json; charset=utf-8" crlf crlf
            . payloadJson crlf
            . "--" boundary crlf
            . 'Content-Disposition: form-data; name="files[0]"; filename="' uploadFileName '"' crlf
            . "Content-Type: image/png" crlf crlf
        tailStr := crlf "--" boundary "--" crlf

        headLen := StrPut(headStr, "UTF-8") - 1
        tailLen := StrPut(tailStr, "UTF-8") - 1
        totalSize := headLen + fileSize + tailLen

        safeArr := ComObjArray(0x11, totalSize) ; VT_UI1 byte array
        pData := 0
        if (DllCall("oleaut32\SafeArrayAccessData", "Ptr", ComObjValue(safeArr), "Ptr*", &pData) != 0 || !pData)
            return ""

        try {
            headBuf := Buffer(headLen)
            StrPut(headStr, headBuf, headLen, "UTF-8")
            DllCall("RtlMoveMemory", "Ptr", pData, "Ptr", headBuf.Ptr, "UPtr", headLen)

            ; Read PNG straight into the SafeArray (no duplicate fileBuf in RAM)
            if (f.RawRead(pData + headLen, fileSize) != fileSize)
                return ""

            tailBuf := Buffer(tailLen)
            StrPut(tailStr, tailBuf, tailLen, "UTF-8")
            DllCall("RtlMoveMemory", "Ptr", pData + headLen + fileSize, "Ptr", tailBuf.Ptr, "UPtr", tailLen)
        } finally {
            DllCall("oleaut32\SafeArrayUnaccessData", "Ptr", ComObjValue(safeArr))
        }

        return safeArr
    } finally {
        if IsObject(f)
            try f.Close()
    }
}

GetMainRobloxItem() {
    global activeWindows
    for item in activeWindows {
        if (item.type = "roblox" && WinExist(item.hwnd))
            return item
    }
    return ""
}