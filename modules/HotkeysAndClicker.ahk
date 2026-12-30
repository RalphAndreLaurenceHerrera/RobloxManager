; ==============================================================================
; INITIALIZATION WINDOW, ARRANGE MODE, WINDOWED MAXIMIZE (F9) & CURSOR LOCK (F7)
; ==============================================================================

InitAllWindows(resetXmlGfx := true) {
    global activeWindows, inactiveWindows, MAX_ACTIVE_ROBLOX, wasGroupFocused, lastRaisedFg, splitMode, currentMain
    CloseSidebarPopover()
    splitMode := false
    activeWindows := []
    inactiveWindows := []
    wasGroupFocused := false
    lastRaisedFg := 0

    if (resetXmlGfx)
        WriteSavedRobloxGraphicsLevel(1)
    allCandidates := DiscoverAllTargetWindows()
    robloxAdded := 0

    for candidate in allCandidates {
        if (candidate.type = "lounge") {
            activeWindows.Push(candidate)
        } else if (robloxAdded < MAX_ACTIVE_ROBLOX) {
            activeWindows.Push(candidate)
            robloxAdded += 1
        } else {
            inactiveWindows.Push(candidate)
        }
    }

    ApplyLayout()
    if (resetXmlGfx) {
        for item in activeWindows {
            if (item.type = "roblox" && WinExist(item.hwnd)) {
                item.gfxLevel := 1
                ApplyRobloxGraphicsQuality(item.hwnd, 1, false)
            }
        }
    }
    if (activeWindows.Length > 0) {
        focusHwnd := currentMain ? currentMain : activeWindows[1].hwnd
        MarkWindowSwitched(focusHwnd)
        WinActivate(focusHwnd)
        CenterMouseOnWindow(focusHwnd)
        UpdateWindowTimers(true)
        RaiseManagedGroup(focusHwnd)
        lastRaisedFg := focusHwnd
        wasGroupFocused := true
    }
}
OnInitMouseDown(wParam, lParam, msg, hwnd) {
    global initGui, initState
    if (!GetGuiHwnd(initGui) || !initState.HasOwnProp("headerHwnd"))
        return
    if (hwnd = initState.headerHwnd || hwnd = initGui.Hwnd) {
        PostMessage(0x00A1, 2, 0, , initGui.Hwnd) ; WM_NCLBUTTONDOWN, HTCAPTION
        return 0
    }
}

CloseInitWindow() {
    global initGui, initState
    OnMessage(0x0201, OnInitMouseDown, 0)
    if IsObject(initGui) {
        try initGui.Destroy()
    }
    initGui := ""
    initState := {}
}

CollectInitCandidates(existingActive := "", existingInactive := "") {
    global MAX_ACTIVE_ROBLOX
    outActive := []
    outInactive := []

    if IsObject(existingActive) {
        for item in existingActive {
            if WinExist(item.hwnd)
                outActive.Push(item.Clone())
        }
    }
    if IsObject(existingInactive) {
        for item in existingInactive {
            if WinExist(item.hwnd)
                outInactive.Push(item.Clone())
        }
    }

    for candidate in DiscoverAllTargetWindows() {
        if (!IsHwndInList(candidate.hwnd, outActive) && !IsHwndInList(candidate.hwnd, outInactive)) {
            if (candidate.type = "lounge") {
                if (!HasLoungeInList(outActive))
                    outActive.Push(candidate)
                else
                    outInactive.Push(candidate)
            } else {
                candidate.name := NextAvailableRobloxName(outActive, outInactive)
                candidate.farmAltTab := false
                candidate.useF1 := true
                candidate.autoCycle := true
                LoadWindowCheckboxPrefs(candidate)
                if (CountRobloxInList(outActive) < MAX_ACTIVE_ROBLOX)
                    outActive.Push(candidate)
                else
                    outInactive.Push(candidate)
            }
        }
    }

    return {active: outActive, inactive: outInactive}
}

OpenInitSettingsWindow() {
    global initGui, activeWindows, inactiveWindows
    CloseSidebarPopover()
    ScanCustomMacros()

    if (GetGuiHwnd(initGui)) {
        WinActivate(initGui.Hwnd)
        return
    }

    merged := CollectInitCandidates(activeWindows, inactiveWindows)
    BuildInitSettingsGui(merged.active, merged.inactive)
}

ReadInitDraft() {
    global initState
    if (!initState.HasOwnProp("chkResetGfx"))
        return ""
    return {
        resetXml: (initState.chkResetGfx.Value = 1),
        splitEnabled: (initState.chkSplit.Value = 1),
        splitOrientIdx: initState.ddSplitOrient.Value,
        shotEnabled: (initState.chkShot.Value = 1),
        shotMin: initState.edtShotMin.Value,
        shotWhIdx: initState.ddShotWh.Value,
        discEnabled: (initState.chkDisc.Value = 1),
        discCd: initState.edtDiscCd.Value,
        showTimers: (initState.chkTimers.Value = 1),
        whiteMin: initState.edtWhite.Value,
        blueMin: initState.edtBlue.Value
    }
}

BuildInitSettingsGui(initActive, initInactive, draft := "") {
    global initGui, initState, MAX_ACTIVE_ROBLOX, savedWebhooks, resetXmlGfxOnInit
    global splitMode, splitOrientation, customMacros
    global autoScreenshotEnabled, autoScreenshotIntervalMin, screenshotWebhookIdx
    global autoDisconnectEnabled, disconnectCooldownMin
    global showWindowTimers, timerWhiteMaxMin, timerBlueMaxMin
    global CLR_CARD_NAVY, CLR_BG_INPUT, CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, CLR_TEXT_MUTED
    global CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT

    dResetXml      := IsObject(draft) ? draft.resetXml       : resetXmlGfxOnInit
    dSplitEnabled  := IsObject(draft) ? draft.splitEnabled   : splitMode
    dSplitOrientIx := IsObject(draft) ? draft.splitOrientIdx : ((splitOrientation = "Vertical") ? 2 : 1)
    dShotEnabled   := IsObject(draft) ? draft.shotEnabled    : autoScreenshotEnabled
    dShotMin       := IsObject(draft) ? draft.shotMin        : FormatCleanMinutes(autoScreenshotIntervalMin)
    dShotWhIdx     := IsObject(draft) ? draft.shotWhIdx      : screenshotWebhookIdx
    dDiscEnabled   := IsObject(draft) ? draft.discEnabled    : autoDisconnectEnabled
    dDiscCd        := IsObject(draft) ? draft.discCd         : FormatCleanMinutes(disconnectCooldownMin)
    dShowTimers    := IsObject(draft) ? draft.showTimers     : showWindowTimers
    dWhiteMin      := IsObject(draft) ? draft.whiteMin       : FormatCleanMinutes(timerWhiteMaxMin)
    dBlueMin       := IsObject(draft) ? draft.blueMin        : FormatCleanMinutes(timerBlueMaxMin)

    oldInit := initGui
    winW := 520
    rowH := 26
    totalRows := initActive.Length + initInactive.Length

    newInit := Gui("-Caption", "RobloxInitSettingsWindow")
    newInit.BackColor := CLR_CARD_NAVY
    newInit.SetFont("s9 Norm c" CLR_TEXT_MAIN, "Segoe UI")
    newInit.OnEvent("Close", (*) => CloseInitWindow())
    newInit.OnEvent("Escape", (*) => CloseInitWindow())

    y := 10
    ; Header (draggable)
    newInit.SetFont("s9 Bold c" CLR_TEXT_MAIN)
    hdrLbl := newInit.AddText("x14 y" y " w" (winW - 60) " h22 +0x200 +0x100", "INITIALIZATION & SETTINGS")
    btnClose := CreateTintedButton(newInit, winW - 36, y, 22, 22, "✕", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, (*) => CloseInitWindow())
    btnClose.lbl.SetFont("s8 Bold")
    y += 28

    ; Section 1: Windows & Per-Window Options
    newInit.AddText("x14 y" y " w" (winW - 28) " h1 Background" CLR_ACCENT)
    y += 8

    newInit.SetFont("s8 Bold c" CLR_TEXT_MUTED)
    newInit.AddText("x14 y" y " w" (winW - 190) " h20 +0x200", "WINDOWS & ORDER (MAX " MAX_ACTIVE_ROBLOX " ROBLOX + LOUNGE)")
    btnArrange := CreateTintedButton(newInit, winW - 170, y - 1, 76, 21, "Arrange", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => OpenArrangeModeFromInit())
    btnArrange.lbl.SetFont("s8 Bold")
    if (CountRobloxInList(initActive) + CountRobloxInList(initInactive) = 0)
        btnArrange.SetEnabled(false)
    btnRefresh := CreateTintedButton(newInit, winW - 88, y - 1, 74, 21, "Refresh", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => (
        curDraft := ReadInitDraft(),
        refreshed := CollectInitCandidates(initState.active, initState.inactive),
        BuildInitSettingsGui(refreshed.active, refreshed.inactive, curDraft)
    ))
    btnRefresh.lbl.SetFont("s8 Bold")
    y += 24

    ; Column headers
    nameW := winW - 280
    gfxX  := winW - 208
    atX   := winW - 148
    f1X   := winW - 116
    autoX := winW - 84
    actX  := winW - 42

    newInit.SetFont("s8 Bold c" CLR_TEXT_MUTED)
    newInit.AddText("x14 y" y " w48 h16 Center", "Order")
    newInit.AddText("x66 y" y " w" nameW " h16", "Name")
    newInit.AddText("x" gfxX " y" y " w52 h16 Center", "GFX")
    newInit.AddText("x" atX " y" y " w30 h16 Center", "A+T")
    newInit.AddText("x" f1X " y" y " w26 h16 Center", "F1")
    newInit.AddText("x" autoX " y" y " w36 h16 Center", "Auto")
    newInit.AddText("x" actX " y" y " w28 h16 Center", "In")
    y += 18

    newInit.SetFont("s8 Norm c" CLR_TEXT_MAIN)
    if (totalRows = 0) {
        newInit.AddText("x14 y" y " w" (winW - 28) " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MUTED " Center +0x200", "No Roblox or Discord Lounge windows detected.")
        y += 26
    } else {
        totalActiveRoblox := CountRobloxInList(initActive)
        robloxSeen := 0
        for idx, item in initActive {
            isLounge := (item.type = "lounge")
            btnUp   := CreateTintedButton(newInit, 14, y, 22, 22, "▲", CLR_BG_INPUT, CLR_ACCENT, CLR_TEXT_MAIN, ((i, *) => MoveInitOrder(i, -1)).Bind(idx))
            btnDown := CreateTintedButton(newInit, 38, y, 22, 22, "▼", CLR_BG_INPUT, CLR_ACCENT, CLR_TEXT_MAIN, ((i, *) => MoveInitOrder(i, 1)).Bind(idx))

            edtName := newInit.AddEdit("x66 y" y " w" nameW " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, item.name)
            edtName.OnEvent("Change", ((i, ctrl, *) => (i <= initState.active.Length ? initState.active[i].name := ctrl.Value : 0)).Bind(idx, edtName))

            if (isLounge) {
                btnUp.SetEnabled(false)
                btnDown.SetEnabled(false)
            } else {
                robloxSeen += 1
                btnUp.SetEnabled(robloxSeen > 1)
                btnDown.SetEnabled(robloxSeen < totalActiveRoblox)

                ddGfx := newInit.AddDropDownList("x" gfxX " y" y " w52 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, ["1","2","3","4","5","6","7","8","9","10"])
                ddGfx.Choose(Max(1, Min(10, Integer(item.gfxLevel))))
                ddGfx.OnEvent("Change", ((i, ctrl, *) => (i <= initState.active.Length ? initState.active[i].gfxLevel := ctrl.Value : 0)).Bind(idx, ddGfx))

                chkAT := newInit.AddCheckBox("x" (atX + 6) " y" y " w18 h22 Checked" (item.farmAltTab ? 1 : 0))
                chkAT.OnEvent("Click", ((i, ctrl, *) => (i <= initState.active.Length ? initState.active[i].farmAltTab := (ctrl.Value = 1) : 0)).Bind(idx, chkAT))

                chkF1 := newInit.AddCheckBox("x" (f1X + 4) " y" y " w18 h22 Checked" (item.useF1 ? 1 : 0))
                chkF1.OnEvent("Click", ((i, ctrl, *) => (i <= initState.active.Length ? initState.active[i].useF1 := (ctrl.Value = 1) : 0)).Bind(idx, chkF1))

                chkAuto := newInit.AddCheckBox("x" (autoX + 9) " y" y " w18 h22 Checked" (item.autoCycle ? 1 : 0))
                chkAuto.OnEvent("Click", ((i, ctrl, *) => (i <= initState.active.Length ? initState.active[i].autoCycle := (ctrl.Value = 1) : 0)).Bind(idx, chkAuto))
            }

            CreateTintedButton(newInit, actX, y, 26, 22, "✕", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, ((i, *) => ToggleInitActive(false, i)).Bind(idx))
            y += rowH
        }

        for idx, item in initInactive {
            edtIn := newInit.AddEdit("x14 y" y " w" (winW - 62) " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MUTED, item.name)
            edtIn.OnEvent("Change", ((i, ctrl, *) => (i <= initState.inactive.Length ? initState.inactive[i].name := ctrl.Value : 0)).Bind(idx, edtIn))
            CreateTintedButton(newInit, actX, y, 26, 22, "+", CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, ((i, *) => ToggleInitActive(true, i)).Bind(idx))
            y += rowH
        }
    }

    y += 2
    chkResetGfx := newInit.AddCheckBox("x14 y" y " w" (winW - 28) " h22 Checked" (dResetXml ? 1 : 0), " Reset saved Roblox graphics XML to level 1 on initialize")
    y += 24

    chkSplit := newInit.AddCheckBox("x14 y" y " w220 h22 Checked" (dSplitEnabled ? 1 : 0), " Split Screen (max 2 Roblox windows)")
    ddSplitOrient := newInit.AddDropDownList("x250 y" (y - 1) " w120 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, ["Horizontal", "Vertical"])
    ddSplitOrient.Choose(dSplitOrientIx)
    ddSplitOrient.Enabled := dSplitEnabled
    chkSplit.OnEvent("Click", (ctrl, *) => (ddSplitOrient.Enabled := (ctrl.Value = 1)))
    y += 28

    ; Section 2: Screenshots & Disconnect
    newInit.AddText("x14 y" y " w" (winW - 28) " h1 Background" CLR_ACCENT)
    y += 8
    newInit.SetFont("s8 Bold c" CLR_TEXT_MUTED)
    newInit.AddText("x14 y" y " w" (winW - 28) " h16", "SCREENSHOTS & DISCONNECT")
    y += 20

    newInit.SetFont("s9 Norm c" CLR_TEXT_MAIN)
    chkShot := newInit.AddCheckBox("x14 y" y " w220 h22 Checked" (dShotEnabled ? 1 : 0), " Auto Discord Screenshot")
    newInit.SetFont("s8 Norm c" CLR_TEXT_MUTED)
    newInit.AddText("x250 y" y " w105 h22 +0x200", "Interval (minutes):")
    newInit.SetFont("s9 Norm c" CLR_TEXT_MAIN)
    edtShotMin := newInit.AddEdit("x360 y" y " w64 h22 Center Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, dShotMin)
    y += 28

    newInit.SetFont("s8 Norm c" CLR_TEXT_MUTED)
    newInit.AddText("x14 y" y " w100 h22 +0x200", "Alert/Snap Webhook:")
    whItems := []
    for wh in savedWebhooks {
        tag := (wh.username != "") ? (" (" wh.username ")") : ""
        whItems.Push(wh.label . tag)
    }
    if (whItems.Length = 0)
        whItems.Push("No webhooks saved (add in 💬)")
    newInit.SetFont("s9 Norm c" CLR_TEXT_MAIN)
    ddShotWh := newInit.AddDropDownList("x120 y" y " w" (winW - 134) " Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, whItems)
    ddShotWh.Choose(savedWebhooks.Length > 0 ? Max(1, Min(savedWebhooks.Length, dShotWhIdx)) : 1)
    y += 28

    chkDisc := newInit.AddCheckBox("x14 y" y " w230 h22 Checked" (dDiscEnabled ? 1 : 0), " Auto-Detect Disconnect & Reconnect")
    newInit.SetFont("s8 Norm c" CLR_TEXT_MUTED)
    newInit.AddText("x250 y" y " w105 h22 +0x200", "Cooldown (min):")
    newInit.SetFont("s9 Norm c" CLR_TEXT_MAIN)
    edtDiscCd := newInit.AddEdit("x360 y" y " w64 h22 Center Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, dDiscCd)
    y += 30

    ; Section 3: Top-Right Timer Badges
    newInit.AddText("x14 y" y " w" (winW - 28) " h1 Background" CLR_ACCENT)
    y += 8
    newInit.SetFont("s8 Bold c" CLR_TEXT_MUTED)
    newInit.AddText("x14 y" y " w" (winW - 28) " h16", "TOP-RIGHT TIMER BADGES")
    y += 20

    newInit.SetFont("s9 Norm c" CLR_TEXT_MAIN)
    chkTimers := newInit.AddCheckBox("x14 y" y " w260 h22 Checked" (dShowTimers ? 1 : 0), " Show Top-Right Timers on Roblox Windows")
    y += 26

    newInit.SetFont("s8 Bold cFFFFFF")
    newInit.AddText("x14 y" y " w66 h22 +0x200", "● White <")
    newInit.SetFont("s9 Norm c" CLR_TEXT_MAIN)
    edtWhite := newInit.AddEdit("x82 y" y " w56 h22 Center Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, dWhiteMin)
    newInit.SetFont("s8 Norm c" CLR_TEXT_MUTED)
    newInit.AddText("x144 y" y " w30 h22 +0x200", "min")

    newInit.SetFont("s8 Bold c4D8BFF")
    newInit.AddText("x188 y" y " w60 h22 +0x200", "● Blue <")
    newInit.SetFont("s9 Norm c" CLR_TEXT_MAIN)
    edtBlue := newInit.AddEdit("x250 y" y " w56 h22 Center Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, dBlueMin)
    newInit.SetFont("s8 Norm c" CLR_TEXT_MUTED)
    newInit.AddText("x312 y" y " w30 h22 +0x200", "min")

    newInit.SetFont("s8 Bold cFF4D4D")
    newInit.AddText("x356 y" y " w148 h22 +0x200", "● Red ≥ Blue limit")
    y += 34

    ; Footer buttons
    btnW := (winW - 36) // 2
    btnCancel := CreateTintedButton(newInit, 14, y, btnW, 30, "CANCEL", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, (*) => CloseInitWindow())
    btnStart  := CreateTintedButton(newInit, 22 + btnW, y, btnW, 30, "INITIALIZE", CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, (*) => CommitInitWindowAndLaunch())
    btnCancel.lbl.SetFont("s9 Bold")
    btnStart.lbl.SetFont("s9 Bold")
    totalH := y + 44

    ; Outer #315EFD border
    newInit.AddText("x0 y0 w" winW " h1 Background" CLR_ACCENT)
    newInit.AddText("x0 y" (totalH - 1) " w" winW " h1 Background" CLR_ACCENT)
    newInit.AddText("x0 y0 w1 h" totalH " Background" CLR_ACCENT)
    newInit.AddText("x" (winW - 1) " y0 w1 h" totalH " Background" CLR_ACCENT)

    initState := {
        active: initActive, inactive: initInactive, headerHwnd: hdrLbl.Hwnd,
        chkResetGfx: chkResetGfx, chkSplit: chkSplit, ddSplitOrient: ddSplitOrient,
        chkShot: chkShot, edtShotMin: edtShotMin, ddShotWh: ddShotWh,
        chkDisc: chkDisc, edtDiscCd: edtDiscCd, chkTimers: chkTimers,
        edtWhite: edtWhite, edtBlue: edtBlue
    }

    if (GetGuiHwnd(oldInit)) {
        try WinGetPos(&scrX, &scrY, , , oldInit.Hwnd)
        catch {
            MonitorGetWorkArea(1, &ml, &mt, &mr, &mb)
            scrX := ml + (((mr - ml) - winW) // 2)
            scrY := mt + (((mb - mt) - totalH) // 2)
        }
    } else {
        MonitorGetWorkArea(1, &ml, &mt, &mr, &mb)
        scrX := ml + (((mr - ml) - winW) // 2)
        scrY := mt + (((mb - mt) - totalH) // 2)
    }

    OnMessage(0x0201, OnInitMouseDown)
    initGui := newInit
    initGui.Show("x" scrX " y" scrY " w" winW " h" totalH)
    if IsObject(oldInit) {
        try oldInit.Destroy()
    }
}

MoveInitOrder(idx, offset) {
    global initState
    if (!initState.HasOwnProp("active") || idx < 1 || idx > initState.active.Length || initState.active[idx].type = "lounge")
        return

    step := (offset > 0) ? 1 : -1
    targetIdx := idx + step
    while (targetIdx >= 1 && targetIdx <= initState.active.Length && initState.active[targetIdx].type = "lounge")
        targetIdx += step
    if (targetIdx < 1 || targetIdx > initState.active.Length)
        return

    temp := initState.active[idx]
    initState.active[idx] := initState.active[targetIdx]
    initState.active[targetIdx] := temp
    BuildInitSettingsGui(initState.active, initState.inactive, ReadInitDraft())
}

ToggleInitActive(fromInactive, idx) {
    global initState, MAX_ACTIVE_ROBLOX
    if (!initState.HasOwnProp("active"))
        return

    if (!fromInactive) {
        if (idx < 1 || idx > initState.active.Length)
            return
        initState.inactive.Push(initState.active.RemoveAt(idx))
    } else {
        if (idx < 1 || idx > initState.inactive.Length)
            return
        item := initState.inactive[idx]
        if (item.type = "lounge" && HasLoungeInList(initState.active))
            return
        if (item.type = "roblox" && CountRobloxInList(initState.active) >= MAX_ACTIVE_ROBLOX)
            return
        initState.inactive.RemoveAt(idx)
        initState.active.Push(item)
    }

    BuildInitSettingsGui(initState.active, initState.inactive, ReadInitDraft())
}

CommitInitWindowAndLaunch() {
    global initState, activeWindows, inactiveWindows, currentMain, wasGroupFocused, lastRaisedFg
    global splitMode, splitOrientation, resetXmlGfxOnInit
    global autoScreenshotEnabled, autoScreenshotIntervalMin, screenshotWebhookIdx, savedWebhooks, lastScreenshotTick
    global autoDisconnectEnabled, disconnectCooldownMin
    global showWindowTimers, timerWhiteMaxMin, timerBlueMaxMin

    if (!initState.HasOwnProp("active")) {
        CloseInitWindow()
        return
    }

    ; 1. Save screenshot/disconnect/timer/layout settings
    sMin := IsNumber(Trim(initState.edtShotMin.Value)) ? Number(Trim(initState.edtShotMin.Value)) : autoScreenshotIntervalMin
    dMin := IsNumber(Trim(initState.edtDiscCd.Value)) ? Number(Trim(initState.edtDiscCd.Value)) : disconnectCooldownMin
    wMin := IsNumber(Trim(initState.edtWhite.Value)) ? Number(Trim(initState.edtWhite.Value)) : timerWhiteMaxMin
    bMin := IsNumber(Trim(initState.edtBlue.Value)) ? Number(Trim(initState.edtBlue.Value)) : timerBlueMaxMin

    sMin := Max(0.1, sMin)
    dMin := Max(0.1, dMin)
    wMin := Max(0.1, wMin)
    bMin := Max(wMin + 0.1, bMin)

    wasShotEnabled := autoScreenshotEnabled
    splitMode                 := (initState.chkSplit.Value = 1)
    splitOrientation          := (initState.ddSplitOrient.Value = 2) ? "Vertical" : "Horizontal"
    autoScreenshotEnabled     := (initState.chkShot.Value = 1)
    autoScreenshotIntervalMin := sMin
    autoDisconnectEnabled     := (initState.chkDisc.Value = 1)
    disconnectCooldownMin     := dMin
    showWindowTimers          := (initState.chkTimers.Value = 1)
    timerWhiteMaxMin          := wMin
    timerBlueMaxMin           := bMin
    resetXmlGfxOnInit         := (initState.chkResetGfx.Value = 1)

    if (savedWebhooks.Length > 0 && initState.ddShotWh.Value >= 1 && initState.ddShotWh.Value <= savedWebhooks.Length)
        screenshotWebhookIdx := initState.ddShotWh.Value
    if (!wasShotEnabled && autoScreenshotEnabled)
        lastScreenshotTick := A_TickCount

    SaveTimerAndAutoSettings()
    SaveLayoutSettings()

    resetXml := resetXmlGfxOnInit
    chosenActive := FilterValidWindows(initState.active)
    chosenInactive := FilterValidWindows(initState.inactive)

    ; Enforce max 2 active Roblox windows when Split Screen is checked
    if (splitMode) {
        seenRoblox := 0
        i := 1
        while (i <= chosenActive.Length) {
            if (chosenActive[i].type = "roblox") {
                seenRoblox += 1
                if (seenRoblox > 2) {
                    chosenInactive.Push(chosenActive.RemoveAt(i))
                    continue
                }
            }
            i += 1
        }
    }

    SaveAllWindowCheckboxPrefs(chosenActive)
    SaveAllWindowCheckboxPrefs(chosenInactive)
    CloseInitWindow()

    ; 2. Apply chosen windows & launch layout + enabled custom macros
    CloseSidebarPopover()
    activeWindows := chosenActive
    inactiveWindows := chosenInactive
    wasGroupFocused := false
    lastRaisedFg := 0

    if (resetXml)
        WriteSavedRobloxGraphicsLevel(1)

    ApplyLayout()
    SyncRunningCustomMacros()
    if (resetXml) {
        for item in activeWindows {
            if (item.type = "roblox" && WinExist(item.hwnd)) {
                item.gfxLevel := 1
                ApplyRobloxGraphicsQuality(item.hwnd, 1, false)
            }
        }
    }
    if (activeWindows.Length > 0) {
        focusHwnd := currentMain ? currentMain : activeWindows[1].hwnd
        MarkWindowSwitched(focusHwnd)
        WinActivate(focusHwnd)
        WinWaitActive(focusHwnd, , 0.3)
        ReleaseStuckAlt()
        CenterMouseOnWindow(focusHwnd)
        UpdateWindowTimers(true)
        RaiseManagedGroup(focusHwnd)
        lastRaisedFg := focusHwnd
        wasGroupFocused := true
    }
}

; ==============================================================================
; ARRANGE MODE (SCREENSHOT THUMBNAILS — DRAG INTO MAIN / ALT1–ALT4 SLOTS)
; ==============================================================================
CaptureWindowThumbnailHBitmap(hwnd, maxW, maxH, &outW := 0, &outH := 0, forceBitBlt := false) {
    outW := 0
    outH := 0
    if (!hwnd || !WinExist(hwnd) || WinGetMinMax(hwnd) = -1)
        return 0

    try WinGetPos(&wx, &wy, &ww, &wh, hwnd)
    catch
        return 0

    if (ww < 40 || wh < 40 || maxW < 20 || maxH < 20)
        return 0

    hScreenDC := 0, hFullDC := 0, hFullBmp := 0, hFullOld := 0
    hThumbDC := 0, hThumbBmp := 0, hThumbOld := 0
    ok := false

    try {
        hScreenDC := DllCall("GetDC", "Ptr", 0, "Ptr")
        if (!hScreenDC)
            return 0

        hFullDC := DllCall("CreateCompatibleDC", "Ptr", hScreenDC, "Ptr")
        hFullBmp := DllCall("CreateCompatibleBitmap", "Ptr", hScreenDC, "Int", ww, "Int", wh, "Ptr")
        if (!hFullDC || !hFullBmp)
            return 0
        hFullOld := DllCall("SelectObject", "Ptr", hFullDC, "Ptr", hFullBmp, "Ptr")

        ; PW_RENDERFULLCONTENT (0x2) first unless forceBitBlt is requested after a blank frame
        captured := false
        if (!forceBitBlt)
            captured := DllCall("PrintWindow", "Ptr", hwnd, "Ptr", hFullDC, "UInt", 0x2)
        if (!captured)
            captured := DllCall("BitBlt", "Ptr", hFullDC, "Int", 0, "Int", 0, "Int", ww, "Int", wh, "Ptr", hScreenDC, "Int", wx, "Int", wy, "UInt", 0x00CC0020)
        if (!captured)
            return 0

        ; Exact aspect-matched thumbnail dimensions (zero black letterbox bars)
        scale := Min(maxW / ww, maxH / wh)
        drawW := Max(20, Round(ww * scale))
        drawH := Max(20, Round(wh * scale))

        hThumbDC := DllCall("CreateCompatibleDC", "Ptr", hScreenDC, "Ptr")
        hThumbBmp := DllCall("CreateCompatibleBitmap", "Ptr", hScreenDC, "Int", drawW, "Int", drawH, "Ptr")
        if (!hThumbDC || !hThumbBmp)
            return 0
        hThumbOld := DllCall("SelectObject", "Ptr", hThumbDC, "Ptr", hThumbBmp, "Ptr")

        ; HALFTONE downscale (mode 4)
        DllCall("SetStretchBltMode", "Ptr", hThumbDC, "Int", 4)
        DllCall("SetBrushOrgEx", "Ptr", hThumbDC, "Int", 0, "Int", 0, "Ptr", 0)
        DllCall("StretchBlt", "Ptr", hThumbDC, "Int", 0, "Int", 0, "Int", drawW, "Int", drawH
            , "Ptr", hFullDC, "Int", 0, "Int", 0, "Int", ww, "Int", wh, "UInt", 0x00CC0020)

        ; Detach hThumbBmp so caller owns it
        DllCall("SelectObject", "Ptr", hThumbDC, "Ptr", hThumbOld, "Ptr")
        hThumbOld := 0
        outW := drawW
        outH := drawH
        ok := true
    } finally {
        if (hFullOld && hFullDC)
            DllCall("SelectObject", "Ptr", hFullDC, "Ptr", hFullOld, "Ptr")
        if (hFullBmp)
            DllCall("DeleteObject", "Ptr", hFullBmp)
        if (hFullDC)
            DllCall("DeleteDC", "Ptr", hFullDC)
        if (hThumbOld && hThumbDC)
            DllCall("SelectObject", "Ptr", hThumbDC, "Ptr", hThumbOld, "Ptr")
        if (!ok && hThumbBmp) {
            DllCall("DeleteObject", "Ptr", hThumbBmp)
            hThumbBmp := 0
        }
        if (hThumbDC)
            DllCall("DeleteDC", "Ptr", hThumbDC)
        if (hScreenDC)
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hScreenDC)
    }

    return hThumbBmp
}

IsHBitmapBlank(hBmp, w, h) {
    if (!hBmp || w < 10 || h < 10)
        return true
    hDC := 0, hOld := 0
    try {
        hDC := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
        if (!hDC)
            return false
        hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", hBmp, "Ptr")
        first := -1
        for fy in [0.2, 0.5, 0.8] {
            for fx in [0.2, 0.5, 0.8] {
                c := DllCall("GetPixel", "Ptr", hDC, "Int", Round(w * fx), "Int", Round(h * fy), "UInt")
                if (first = -1)
                    first := c
                else if (c != first)
                    return false
            }
        }
        return true
    } finally {
        if (hOld && hDC)
            DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld, "Ptr")
        if (hDC)
            DllCall("DeleteDC", "Ptr", hDC)
    }
}

CaptureWindowAtSizeHBitmap(hwnd, targetW, targetH, &outW := 0, &outH := 0) {
    outW := 0
    outH := 0
    if (!hwnd || !WinExist(hwnd) || WinGetMinMax(hwnd) = -1)
        return 0

    try {
        WinGetPos(&ox, &oy, &ow, &oh, hwnd)
        origStyle := WinGetStyle(hwnd)
    } catch {
        return 0
    }

    hasCaption := (origStyle & 0xC40000) != 0
    MonitorGetWorkArea(1, &ml, &mt, &mr, &mb)
    tmpX := ml + (((mr - ml) - targetW) // 2)
    tmpY := mt + (((mb - mt) - targetH) // 2)

    hBmp := 0
    try {
        ; Activate first so background Roblox clients wake up and repaint after resizing
        WinActivate(hwnd)
        WinWaitActive(hwnd, , 0.4)
        ReleaseStuckAlt()

        if (hasCaption) {
            WinSetStyle("-0xC40000", hwnd)
            DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", tmpX, "Int", tmpY, "Int", targetW, "Int", targetH, "UInt", 0x0034)
        } else {
            DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", tmpX, "Int", tmpY, "Int", targetW, "Int", targetH, "UInt", 0x0014)
        }

        ; Give Roblox time to finish rendering; retry if captured frame is still blank (solid white/black)
        Sleep(350)
        Loop 5 {
            attempt := A_Index
            if (hBmp) {
                DllCall("DeleteObject", "Ptr", hBmp)
                hBmp := 0
            }
            DllCall("gdi32\GdiFlush")
            useBitBlt := (attempt >= 3)
            hBmp := CaptureWindowThumbnailHBitmap(hwnd, targetW, targetH, &outW, &outH, useBitBlt)
            if (hBmp && !IsHBitmapBlank(hBmp, outW, outH))
                break
            Sleep(250)
        }
    } finally {
        try {
            if (hasCaption) {
                WinSetStyle("+0xC40000", hwnd)
                DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", ox, "Int", oy, "Int", ow, "Int", oh, "UInt", 0x0034)
            } else {
                DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", ox, "Int", oy, "Int", ow, "Int", oh, "UInt", 0x0014)
            }
        }
    }
    return hBmp
}

OpenArrangeModeFromInit() {
    global initState, arrangeGui, arrangeState, MAX_ACTIVE_ROBLOX
    global CLR_BG_DARK, CLR_CARD_NAVY, CLR_BG_INPUT, CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, CLR_TEXT_MUTED
    global CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT

    if (!initState.HasOwnProp("active"))
        return

    savedDraft := ReadInitDraft()
    savedActive := []
    savedInactive := []
    for item in initState.active {
        if WinExist(item.hwnd)
            savedActive.Push(item.Clone())
    }
    for item in initState.inactive {
        if WinExist(item.hwnd)
            savedInactive.Push(item.Clone())
    }

    robloxTiles := []
    loungeItems := []
    slotIdx := 0
    for item in savedActive {
        if (item.type = "lounge") {
            loungeItems.Push(item)
        } else {
            slotIdx += 1
            assignedSlot := (slotIdx <= MAX_ACTIVE_ROBLOX) ? slotIdx : 0
            robloxTiles.Push({
                item: item, slot: assignedSlot,
                barGui: "", dragLbl: "", dragLblHwnd: 0, btnF1: "",
                topBdr: "", botBdr: "", rgtBdr: "", lftBdr: "",
                pic: "", fallbackLbl: "",
                curX: 0, curY: 0, curW: 0, curH: 0, lastPicW: 0, lastPicH: 0
            })
        }
    }
    for item in savedInactive {
        if (item.type = "lounge")
            loungeItems.Push(item)
        else
            robloxTiles.Push({
                item: item, slot: 0,
                barGui: "", dragLbl: "", dragLblHwnd: 0, btnF1: "",
                topBdr: "", botBdr: "", rgtBdr: "", lftBdr: "",
                pic: "", fallbackLbl: "",
                curX: 0, curY: 0, curW: 0, curH: 0, lastPicW: 0, lastPicH: 0
            })
    }

    if (robloxTiles.Length = 0)
        return

    CloseInitWindow()
    CloseSidebarPopover()
    SetOverlayChromeVisible(false)

    MonitorGetWorkArea(1, &ml, &mt, &mr, &mb)
    scrW := mr - ml
    scrH := mb - mt
    pad := 16
    gap := 10
    topBarH := 48
    barH := 24
    trayHeaderH := 22

    slotAreaY := topBarH + pad
    slotAreaH := Round((scrH - topBarH - (pad * 3) - trayHeaderH) * 0.68)
    slotW := (scrW - (pad * 2) - (gap * (MAX_ACTIVE_ROBLOX - 1))) // MAX_ACTIVE_ROBLOX
    trayY := slotAreaY + slotAreaH + pad
    trayH := scrH - trayY - pad

    bg := Gui("-Caption +ToolWindow", "RobloxArrangeMode")
    bg.BackColor := CLR_BG_DARK
    bg.SetFont("s9 Norm c" CLR_TEXT_MAIN, "Segoe UI")
    bg.OnEvent("Close", (*) => CloseArrangeWindow(true))
    bg.OnEvent("Escape", (*) => CloseArrangeWindow(true))

    ; Top control bar
    bg.AddText("x0 y0 w" scrW " h" topBarH " Background" CLR_CARD_NAVY)
    bg.AddText("x0 y" (topBarH - 1) " w" scrW " h1 Background" CLR_ACCENT)
    bg.SetFont("s10 Bold c" CLR_TEXT_MAIN)
    bg.AddText("x16 y12 w" (scrW - 430) " h24 +0x200", "ARRANGE MODE  —  Drag each screenshot card into Main or Alt1–Alt4")

    btnAllF1 := CreateTintedButton(bg, scrW - 398, 10, 118, 28, "Toggle All F1", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => ToggleAllArrangeF1())
    btnCancel := CreateTintedButton(bg, scrW - 268, 10, 116, 28, "CANCEL", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, (*) => CloseArrangeWindow(true))
    btnDone := CreateTintedButton(bg, scrW - 140, 10, 124, 28, "DONE", CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, (*) => CommitArrangeMode())
    btnAllF1.lbl.SetFont("s9 Bold")
    btnCancel.lbl.SetFont("s9 Bold")
    btnDone.lbl.SetFont("s9 Bold")

    ; 5 tall phone-like Drop Zones in a single row: Main, Alt1, Alt2, Alt3, Alt4
    slots := []
    Loop MAX_ACTIVE_ROBLOX {
        sIdx := A_Index
        sLabel := DefaultRobloxName(sIdx)
        sx := pad + ((sIdx - 1) * (slotW + gap))
        sy := slotAreaY
        baseColor := (sIdx = 1) ? CLR_ACCENT : CLR_TEXT_MUTED

        bg.AddText("x" sx " y" sy " w" slotW " h" slotAreaH " Background" CLR_BG_INPUT)
        bTop := bg.AddText("x" sx " y" sy " w" slotW " h2 Background" baseColor)
        bBot := bg.AddText("x" sx " y" (sy + slotAreaH - 2) " w" slotW " h2 Background" baseColor)
        bLft := bg.AddText("x" sx " y" sy " w2 h" slotAreaH " Background" baseColor)
        bRgt := bg.AddText("x" (sx + slotW - 2) " y" sy " w2 h" slotAreaH " Background" baseColor)

        bg.SetFont("s12 Bold c" (sIdx = 1 ? CLR_ACCENT : CLR_TEXT_MAIN))
        bg.AddText("x" (sx + 6) " y" (sy + (slotAreaH // 2) - 20) " w" (slotW - 12) " h22 Center BackgroundTrans", sLabel)
        bg.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        bg.AddText("x" (sx + 6) " y" (sy + (slotAreaH // 2) + 4) " w" (slotW - 12) " h18 Center BackgroundTrans", "Drop window here")

        slots.Push({
            idx: sIdx, label: sLabel,
            x: ml + sx, y: mt + sy, w: slotW, h: slotAreaH,
            baseColor: baseColor,
            borders: [bTop, bBot, bLft, bRgt]
        })
    }

    ; Full-width Unassigned / Inactive Tray along the bottom
    bg.AddText("x" pad " y" trayY " w" (scrW - (pad * 2)) " h" (trayH + trayHeaderH) " Background" CLR_BG_INPUT)
    tTop := bg.AddText("x" pad " y" trayY " w" (scrW - (pad * 2)) " h2 Background" CLR_TEXT_MUTED)
    tBot := bg.AddText("x" pad " y" (trayY + trayH + trayHeaderH - 2) " w" (scrW - (pad * 2)) " h2 Background" CLR_TEXT_MUTED)
    tLft := bg.AddText("x" pad " y" trayY " w2 h" (trayH + trayHeaderH) " Background" CLR_TEXT_MUTED)
    tRgt := bg.AddText("x" (scrW - pad - 2) " y" trayY " w2 h" (trayH + trayHeaderH) " Background" CLR_TEXT_MUTED)
    bg.SetFont("s8 Bold c" CLR_TEXT_MUTED)
    bg.AddText("x" (pad + 10) " y" (trayY + 4) " w" (scrW - (pad * 2) - 20) " h16", "UNASSIGNED / INACTIVE TRAY (Drag here to exclude from active layout)")

    tray := {
        x: ml + pad, y: mt + trayY, w: scrW - (pad * 2), h: trayH + trayHeaderH,
        innerY: mt + trayY + trayHeaderH + 4, innerH: trayH - 8,
        baseColor: CLR_TEXT_MUTED,
        borders: [tTop, tBot, tLft, tRgt]
    }

    arrangeGui := bg

    ; Create screenshot cards OWNED by arrangeGui (always sit above arrangeGui, never AlwaysOnTop over other apps)
    for tIdx, tile in robloxTiles {
        bGui := Gui("-Caption +ToolWindow +E0x08000000 +Owner" bg.Hwnd, "ArrangeTileCard_" tIdx)
        bGui.BackColor := CLR_BG_DARK
        bGui.SetFont("s8 Bold c" CLR_TEXT_MAIN, "Segoe UI")
        dragLbl := bGui.AddText("x1 y1 w120 h" (barH - 2) " Background" CLR_TINT_DARK " c" CLR_TEXT_MAIN " +0x200 +0x100", " ⋮⋮ " tile.item.name)
        btnF1 := CreateTintedButton(bGui, 122, 1, 34, barH - 2, "F1", CLR_BG_INPUT, CLR_ACCENT, CLR_TEXT_MAIN, ((i, *) => ToggleArrangeTileF1(i)).Bind(tIdx))
        btnF1.lbl.SetFont("s8 Bold")

        pic := bGui.AddPicture("x1 y" barH " w154 h90 +0x100")
        fallbackLbl := bGui.AddText("x1 y" barH " w154 h90 Background" CLR_BG_DARK " c" CLR_TEXT_MUTED " Center +0x200 +0x100 Hidden", "No preview (minimized)")

        lftBdr := bGui.AddText("x0 y0 w1 h115 Background" CLR_ACCENT)
        rgtBdr := bGui.AddText("x155 y0 w1 h115 Background" CLR_ACCENT)
        topBdr := bGui.AddText("x0 y0 w156 h1 Background" CLR_ACCENT)
        botBdr := bGui.AddText("x0 y114 w156 h1 Background" CLR_ACCENT)

        tile.barGui := bGui
        tile.dragLbl := dragLbl
        tile.dragLblHwnd := dragLbl.Hwnd
        tile.picHwnd := pic.Hwnd
        tile.fallbackHwnd := fallbackLbl.Hwnd
        tile.btnF1 := btnF1
        tile.pic := pic
        tile.fallbackLbl := fallbackLbl
        tile.lftBdr := lftBdr
        tile.rgtBdr := rgtBdr
        tile.topBdr := topBdr
        tile.botBdr := botBdr
        tile.lastMaxW := 0
        tile.lastMaxH := 0
    }

    arrangeState := {
        tiles: robloxTiles, loungeItems: loungeItems,
        slots: slots, tray: tray, barH: barH,
        savedActive: savedActive, savedInactive: savedInactive, savedDraft: savedDraft,
        dragging: false, hoverKey: ""
    }

    ; Capture thumbnails BEFORE showing the dark backdrop so BitBlt fallback can read unobstructed pixels
    LayoutArrangeTiles(true)
    bg.Show("x" ml " y" mt " w" scrW " h" scrH)
    RestackArrangeWindows()
    OnMessage(0x0201, OnArrangeMouseDown)
    WinActivate(bg.Hwnd)
}

LayoutArrangeTiles(forceCapture := false) {
    global arrangeState
    if (!arrangeState.HasOwnProp("tiles"))
        return

    barH := arrangeState.barH
    padIn := 8
    slotMap := Map()
    unassigned := []

    for tile in arrangeState.tiles {
        if (tile.slot >= 1 && tile.slot <= arrangeState.slots.Length)
            slotMap[tile.slot] := tile
        else
            unassigned.Push(tile)
    }

    for sIdx, slot in arrangeState.slots {
        if !slotMap.Has(sIdx)
            continue
        tile := slotMap[sIdx]
        maxW := slot.w - (padIn * 2)
        maxH := Max(60, slot.h - (padIn * 2) - barH)
        PlaceArrangeTileInBox(tile, slot.x + padIn, slot.y + padIn, maxW, maxH, slot.label, forceCapture)
    }

    if (unassigned.Length > 0) {
        tray := arrangeState.tray
        tGap := 10
        availW := tray.w - (padIn * 2) - (tGap * (unassigned.Length - 1))
        tileW := Min(320, Max(160, availW // unassigned.Length))
        tileH := Max(50, tray.innerH - barH - 4)
        totalUsed := (tileW * unassigned.Length) + (tGap * (unassigned.Length - 1))
        startX := tray.x + ((tray.w - totalUsed) // 2)
        for idx, tile in unassigned {
            bx := startX + ((idx - 1) * (tileW + tGap))
            by := tray.innerY
            PlaceArrangeTileInBox(tile, bx, by, tileW, tileH, "Unassigned", forceCapture)
        }
    }

    RestackArrangeWindows()
}

PlaceArrangeTileInBox(tile, boxX, boxY, maxW, maxH, labelText, forceCapture := false) {
    global arrangeState
    barH := arrangeState.barH
    btnW := 34
    availPicW := Max(20, maxW - 2)
    availPicH := Max(20, maxH - 1)

    ; Temporarily resize the Roblox window to the slot's portrait size so the screenshot fills edge-to-edge with zero black bars
    if (forceCapture || tile.lastMaxW != availPicW || tile.lastMaxH != availPicH) {
        outW := 0, outH := 0
        hBmp := CaptureWindowAtSizeHBitmap(tile.item.hwnd, availPicW, availPicH, &outW, &outH)
        if (hBmp && outW > 0 && outH > 0) {
            tile.pic.Visible := true
            tile.fallbackLbl.Visible := false
            tile.pic.Value := "HBITMAP:*" hBmp
            DllCall("DeleteObject", "Ptr", hBmp)
            tile.lastPicW := outW
            tile.lastPicH := outH
        } else {
            tile.pic.Visible := false
            tile.fallbackLbl.Visible := true
            tile.lastPicW := availPicW
            tile.lastPicH := availPicH
        }
        tile.lastMaxW := availPicW
        tile.lastMaxH := availPicH
    }

    picW := tile.lastPicW
    picH := tile.lastPicH
    cardW := picW + 2
    cardH := barH + picH + 1

    ; Center card cleanly inside the drop zone / tray cell
    cx := boxX + ((maxW - cardW) // 2)
    cy := boxY + (((maxH + barH) - cardH) // 2)
    tile.curX := cx, tile.curY := cy, tile.curW := cardW, tile.curH := cardH

    tile.dragLbl.Move(1, 1, Max(40, cardW - btnW - 3), barH - 2)
    tile.dragLbl.Value := " ⋮⋮ " labelText " (" tile.item.name ")"
    tile.btnF1.top.Move(cardW - btnW - 1, 0, btnW)
    tile.btnF1.bot.Move(cardW - btnW - 1, barH - 2, btnW)
    tile.btnF1.left.Move(cardW - btnW - 1, 0, 1, barH - 1)
    tile.btnF1.right.Move(cardW - 2, 0, 1, barH - 1)
    tile.btnF1.lbl.Move(cardW - btnW, 1, btnW - 2, barH - 3)

    tile.pic.Move(1, barH, picW, picH)
    tile.fallbackLbl.Move(1, barH, picW, picH)
    tile.lftBdr.Move(0, 0, 1, cardH)
    tile.rgtBdr.Move(cardW - 1, 0, 1, cardH)
    tile.topBdr.Move(0, 0, cardW, 1)
    tile.botBdr.Move(0, cardH - 1, cardW, 1)

    tile.barGui.Show("x" cx " y" cy " w" cardW " h" cardH " NoActivate")
}

RestackArrangeWindows(topTileIdx := 0) {
    global arrangeGui, arrangeState
    if (!GetGuiHwnd(arrangeGui) || !arrangeState.HasOwnProp("tiles"))
        return

    ordered := []
    if (topTileIdx >= 1 && topTileIdx <= arrangeState.tiles.Length) {
        if (h := GetGuiHwnd(arrangeState.tiles[topTileIdx].barGui))
            ordered.Push(h)
    }
    for idx, t in arrangeState.tiles {
        if (idx = topTileIdx)
            continue
        if (h := GetGuiHwnd(t.barGui))
            ordered.Push(h)
    }

    ; Keep all owned cards ordered cleanly above arrangeGui in NORMAL Z-order (never HWND_TOPMOST)
    prevHwnd := 0 ; HWND_TOP
    for hwnd in ordered {
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", prevHwnd, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0213)
        prevHwnd := hwnd
    }
}

OnArrangeMouseDown(wParam, lParam, msg, hwnd) {
    global arrangeGui, arrangeState
    if (!GetGuiHwnd(arrangeGui) || !arrangeState.HasOwnProp("tiles") || arrangeState.dragging)
        return
    for idx, tile in arrangeState.tiles {
        if (hwnd = tile.dragLblHwnd || hwnd = tile.picHwnd || hwnd = tile.fallbackHwnd || hwnd = GetGuiHwnd(tile.barGui)) {
            SetTimer(StartArrangeTileDrag.Bind(idx), -1)
            return 0
        }
    }
}

SetArrangeZoneBorders(zone, color) {
    for b in zone.borders {
        b.Opt("Background" color)
        b.Redraw()
    }
}

UpdateArrangeHoverHighlight(mx, my) {
    global arrangeState, CLR_GREEN_BDR
    newKey := ""
    for slot in arrangeState.slots {
        if (mx >= slot.x && mx <= slot.x + slot.w && my >= slot.y && my <= slot.y + slot.h) {
            newKey := "slot:" slot.idx
            break
        }
    }
    if (newKey = "") {
        tr := arrangeState.tray
        if (mx >= tr.x && mx <= tr.x + tr.w && my >= tr.y && my <= tr.y + tr.h)
            newKey := "tray"
    }

    if (newKey = arrangeState.hoverKey)
        return

    arrangeState.hoverKey := newKey
    for slot in arrangeState.slots {
        SetArrangeZoneBorders(slot, (newKey = "slot:" slot.idx) ? CLR_GREEN_BDR : slot.baseColor)
    }
    SetArrangeZoneBorders(arrangeState.tray, (newKey = "tray") ? CLR_GREEN_BDR : arrangeState.tray.baseColor)
}

ClearArrangeHoverHighlights() {
    global arrangeState
    if (!arrangeState.HasOwnProp("slots"))
        return
    arrangeState.hoverKey := ""
    for slot in arrangeState.slots
        SetArrangeZoneBorders(slot, slot.baseColor)
    SetArrangeZoneBorders(arrangeState.tray, arrangeState.tray.baseColor)
}

StartArrangeTileDrag(tileIdx) {
    global arrangeGui, arrangeState
    if (!GetGuiHwnd(arrangeGui) || !arrangeState.HasOwnProp("tiles") || tileIdx < 1 || tileIdx > arrangeState.tiles.Length)
        return
    if (arrangeState.dragging || !GetKeyState("LButton", "P"))
        return

    arrangeState.dragging := true
    tile := arrangeState.tiles[tileIdx]

    try {
        MouseGetPos(&mx0, &my0)
        bx0 := tile.curX
        by0 := tile.curY
        RestackArrangeWindows(tileIdx)

        while GetKeyState("LButton", "P") {
            MouseGetPos(&mx, &my)
            nx := bx0 + (mx - mx0)
            ny := by0 + (my - my0)
            if (h := GetGuiHwnd(tile.barGui))
                DllCall("SetWindowPos", "Ptr", h, "Ptr", 0, "Int", nx, "Int", ny, "Int", 0, "Int", 0, "UInt", 0x0415)
            UpdateArrangeHoverHighlight(mx, my)
            Sleep(12)
        }

        MouseGetPos(&mxEnd, &myEnd)
        targetSlot := 0
        for slot in arrangeState.slots {
            if (mxEnd >= slot.x && mxEnd <= slot.x + slot.w && myEnd >= slot.y && myEnd <= slot.y + slot.h) {
                targetSlot := slot.idx
                break
            }
        }
        inTray := false
        tr := arrangeState.tray
        if (targetSlot = 0 && mxEnd >= tr.x && mxEnd <= tr.x + tr.w && myEnd >= tr.y && myEnd <= tr.y + tr.h)
            inTray := true

        oldSlot := tile.slot
        if (targetSlot > 0 && targetSlot != oldSlot) {
            for otherIdx, other in arrangeState.tiles {
                if (otherIdx != tileIdx && other.slot = targetSlot) {
                    other.slot := oldSlot
                    break
                }
            }
            tile.slot := targetSlot
        } else if (inTray) {
            tile.slot := 0
        }

        ClearArrangeHoverHighlights()
        LayoutArrangeTiles(false)
    } finally {
        arrangeState.dragging := false
    }
}

SetArrangeCardsVisible(vis) {
    global arrangeGui, arrangeState
    if (GetGuiHwnd(arrangeGui)) {
        if (vis)
            arrangeGui.Show("NoActivate")
        else
            arrangeGui.Hide()
    }
    if (!arrangeState.HasOwnProp("tiles"))
        return
    for tile in arrangeState.tiles {
        if (GetGuiHwnd(tile.barGui)) {
            if (vis)
                tile.barGui.Show("NoActivate")
            else
                tile.barGui.Hide()
        }
    }
}

RestoreArrangeForeground() {
    global arrangeGui
    if (GetGuiHwnd(arrangeGui)) {
        DllCall("SetWindowPos", "Ptr", arrangeGui.Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
        WinActivate(arrangeGui.Hwnd)
    }
    RestackArrangeWindows()
}

ToggleArrangeTileF1(tileIdx) {
    global arrangeState
    if (!arrangeState.HasOwnProp("tiles") || tileIdx < 1 || tileIdx > arrangeState.tiles.Length)
        return
    tile := arrangeState.tiles[tileIdx]
    hwnd := tile.item.hwnd
    if !WinExist(hwnd)
        return
    SetArrangeCardsVisible(false)
    try {
        WinActivate(hwnd)
        WinWaitActive(hwnd, , 0.3)
        ReleaseStuckAlt()
        if (WinActive(hwnd)) {
            Send("{F1}")
            Sleep(140)
        }
        tile.lastMaxW := 0 ; Force recapture inside LayoutArrangeTiles
    } finally {
        LayoutArrangeTiles(false)
        SetArrangeCardsVisible(true)
        RestoreArrangeForeground()
    }
}

ToggleAllArrangeF1() {
    global arrangeState
    if (!arrangeState.HasOwnProp("tiles"))
        return
    SetArrangeCardsVisible(false)
    try {
        for tile in arrangeState.tiles {
            hwnd := tile.item.hwnd
            if !WinExist(hwnd)
                continue
            WinActivate(hwnd)
            WinWaitActive(hwnd, , 0.3)
            ReleaseStuckAlt()
            if (WinActive(hwnd)) {
                Send("{F1}")
                Sleep(140)
            }
            tile.lastMaxW := 0 ; Force recapture inside LayoutArrangeTiles
        }
    } finally {
        LayoutArrangeTiles(false)
        SetArrangeCardsVisible(true)
        RestoreArrangeForeground()
    }
}

CloseArrangeWindow(reopenInit := false) {
    global arrangeGui, arrangeState
    OnMessage(0x0201, OnArrangeMouseDown, 0)

    hasState := arrangeState.HasOwnProp("tiles")
    reopenActive := hasState ? arrangeState.savedActive : ""
    reopenInactive := hasState ? arrangeState.savedInactive : ""
    reopenDraft := hasState ? arrangeState.savedDraft : ""

    if (hasState) {
        for tile in arrangeState.tiles {
            if IsObject(tile.barGui) {
                try tile.barGui.Destroy()
            }
        }
    }

    if IsObject(arrangeGui) {
        try arrangeGui.Destroy()
    }
    arrangeGui := ""
    arrangeState := {}

    if (reopenInit && IsObject(reopenActive))
        BuildInitSettingsGui(reopenActive, reopenInactive, reopenDraft)
}

CommitArrangeMode() {
    global arrangeState, MAX_ACTIVE_ROBLOX
    if (!arrangeState.HasOwnProp("tiles")) {
        CloseArrangeWindow(false)
        return
    }

    slotMap := Map()
    unassigned := []
    for tile in arrangeState.tiles {
        if (tile.slot >= 1 && tile.slot <= MAX_ACTIVE_ROBLOX && WinExist(tile.item.hwnd))
            slotMap[tile.slot] := tile.item
        else if WinExist(tile.item.hwnd)
            unassigned.Push(tile.item)
    }

    newActive := []
    Loop MAX_ACTIVE_ROBLOX {
        sIdx := A_Index
        if slotMap.Has(sIdx) {
            it := slotMap[sIdx].Clone()
            it.name := DefaultRobloxName(sIdx)
            LoadWindowCheckboxPrefs(it)
            newActive.Push(it)
        }
    }

    newInactive := []
    for it in unassigned {
        c := it.Clone()
        newInactive.Push(c)
    }

    loungeAdded := false
    for lItem in arrangeState.loungeItems {
        if !WinExist(lItem.hwnd)
            continue
        if (!loungeAdded) {
            newActive.Push(lItem.Clone())
            loungeAdded := true
        } else {
            newInactive.Push(lItem.Clone())
        }
    }

    savedDraft := arrangeState.savedDraft
    CloseArrangeWindow(false)
    BuildInitSettingsGui(newActive, newInactive, savedDraft)
}

MaximizeAllWindowed() {
    global labelPool, timerPool, cursorLocked, wasGroupFocused, lastRaisedFg, splitMode
    global autoScreenshotEnabled, autoDisconnectEnabled
    StopAllCustomMacros()
    autoScreenshotEnabled := false
    autoDisconnectEnabled := false
    cursorLocked := false
    splitMode := false
    wasGroupFocused := false
    lastRaisedFg := 0
    UnlockCursor()
    CloseArrangeWindow(false)
    CloseInitWindow()
    CloseSidebarPopover()
    DestroyOverlayChrome()

    for entry in labelPool {
        if IsObject(entry.gui) {
            try entry.gui.Destroy()
        }
    }
    labelPool := []

    for entry in timerPool {
        if IsObject(entry.gui) {
            try entry.gui.Destroy()
        }
    }
    timerPool := []

    ; Restore Roblox windows to windowed maximize
    for hwnd in WinGetList("ahk_exe RobloxPlayerBeta.exe") {
        WinSetStyle("+0xC40000", hwnd)
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", 100, "Int", 100, "Int", 800, "Int", 600, "UInt", 0x0027)
        WinMaximize(hwnd)
    }

    ; Restore Discord "Lounge" windows to normal floating windows
    for hwnd in WinGetList("ahk_exe Discord.exe") {
        try {
            if (InStr(WinGetTitle(hwnd), "Lounge")) {
                WinSetStyle("+0xC40000", hwnd)
                DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", 140, "Int", 140, "Int", 960, "Int", 540, "UInt", 0x0027)
            }
        }
    }
}

CloseAll() {
    MaximizeAllWindowed()
    ExitApp()
}

LockCursorToWindow(hwnd) {
    rect := Buffer(16, 0)
    if DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rect) {
        DllCall("ClipCursor", "Ptr", rect)
    }
}

UnlockCursor() {
    DllCall("ClipCursor", "Ptr", 0)
}

$F7:: {
    global cursorLocked, USE_CURSOR_LOCK
    if (!USE_CURSOR_LOCK)
        return
    cursorLocked := !cursorLocked
    if (!cursorLocked) {
        UnlockCursor()
    } else if (activeHwnd := WinActive("ahk_exe RobloxPlayerBeta.exe")) {
        LockCursorToWindow(activeHwnd)
    }
}

$F9:: CloseAll()
$F10:: {
    static f10Busy := false
    static lastF10Tick := 0
    global isSwapping, disconnectChecking, isBuildingPopover

    ; Drop spammed presses while busy or still within the 350 ms post-swap cooldown
    if (f10Busy || isSwapping || disconnectChecking || isBuildingPopover)
        return
    if (lastF10Tick != 0 && (A_TickCount - lastF10Tick) < 350)
        return

    f10Busy := true
    try {
        ; Clear any logically stuck Alt state before rotating / sending F1
        ReleaseStuckAlt()

        RotateToNextWindow()
    } finally {
        KeyWait("F10", "T0.5") ; Ignore key-repeat spam if F10 is held
        ReleaseStuckAlt()
        lastF10Tick := A_TickCount
        f10Busy := false
    }
}
