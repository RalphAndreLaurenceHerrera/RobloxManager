; ==============================================================================
; SIDEBAR POPOVER MANAGER + TAB 1 (EDIT/ORDER) & TAB 2 (SPLIT SCREEN)
; ==============================================================================

ToggleSidebarTab(tabName) {
    global activeTab, popGui, isBuildingPopover
    if (isBuildingPopover)
        return

    if (activeTab = tabName && GetGuiHwnd(popGui)) {
        CloseActivePopoverAndFocusMain()
        return
    }
    OpenSidebarTab(tabName)
}

CloseActivePopoverAndFocusMain() {
    global currentMain, wasGroupFocused, lastRaisedFg, isBuildingPopover
    isBuildingPopover := true
    try {
        CloseSidebarPopover()
        if (currentMain && WinExist(currentMain)) {
            MarkWindowSwitched(currentMain)
            RaiseManagedGroup(currentMain)
            if (!WinActive(currentMain))
                WinActivate(currentMain)
            lastRaisedFg := currentMain
            wasGroupFocused := true
        }
    } finally {
        isBuildingPopover := false
    }
}

CloseSidebarPopover() {
    global popGui, popState, activeTab, activeChatMsgHwnd, activeChatSendFn
    CloseGfxPopup()
    OnMessage(0x0100, OnChatKeyDown, 0) ; Unregister chat Enter handler
    activeChatMsgHwnd := 0
    activeChatSendFn := ""

    if IsObject(popGui) {
        try popGui.Destroy()
    }
    popGui := ""
    popState := {}
    activeTab := ""
    UpdateDockTabStyles()
}

OpenSidebarTab(tabName) {
    global activeTab, cursorLocked, wasGroupFocused, lastRaisedFg, currentMain, isBuildingPopover
    if (isBuildingPopover)
        return

    isBuildingPopover := true
    try {
        cursorLocked := false
        UnlockCursor()

        if (!wasGroupFocused && currentMain && WinExist(currentMain)) {
            RaiseManagedGroup(currentMain)
            lastRaisedFg := currentMain
        }

        activeTab := tabName
        UpdateDockTabStyles()

        if (tabName = "edit")
            BuildEditTabPopover()
        else if (tabName = "macros")
            BuildMacrosTabPopover()
        else if (tabName = "chat")
            BuildChatTabPopover()
        else if (tabName = "auto")
            BuildAutoAndTimersPopover()
    } finally {
        isBuildingPopover := false
    }
}

GetSidebarPopoverGeometry(&popX, &popW, &anchorBottomY) {
    GetLayoutMetrics(&left, &top, &totalW, &totalH, &mainW, &sideW, &mainH, &bottomY, &bottomH)
    popW := 340
    popX := left + mainW - popW - 6
    anchorBottomY := bottomY - 8
}

; ------------------------------------------------------------------------------
; TAB 1: EDIT / ROTATION, GFX SLIDER POPUPS, A+T, & F1 CHECKBOXES
; ------------------------------------------------------------------------------
BuildEditTabPopover() {
    global activeWindows, inactiveWindows, MAX_ACTIVE_ROBLOX, MAX_INACTIVE_SLOTS
    global splitMode, splitOrientation
    global popGui, popState, isBuildingPopover, currentMain, CLR_CARD_NAVY, CLR_BG_INPUT, CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, CLR_TEXT_MUTED
    global CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT

    prevBuild := isBuildingPopover
    isBuildingPopover := true
    try {
        CloseGfxPopup()
        OnMessage(0x0100, OnChatKeyDown, 0)
        oldPop := popGui

        activeWindows := FilterValidWindows(activeWindows)
        inactiveWindows := FilterValidWindows(inactiveWindows)

        ; Sync any newly opened Roblox or Discord "Lounge" windows
        for candidate in DiscoverAllTargetWindows() {
            if (!IsHwndInList(candidate.hwnd, activeWindows) && !IsHwndInList(candidate.hwnd, inactiveWindows)) {
                if (candidate.type = "lounge") {
                    if (!HasLoungeInList(activeWindows))
                        activeWindows.Push(candidate)
                    else
                        inactiveWindows.Push(candidate)
                } else {
                    candidate.name := NextAvailableRobloxName(activeWindows, inactiveWindows)
                    candidate.farmAltTab := false
                    candidate.useF1 := true
                    candidate.autoCycle := true
                    LoadWindowCheckboxPrefs(candidate)
                    if (CountRobloxInList(activeWindows) < MAX_ACTIVE_ROBLOX)
                        activeWindows.Push(candidate)
                    else
                        inactiveWindows.Push(candidate)
                }
            }
        }

        GetSidebarPopoverGeometry(&popX, &popW, &anchorBottomY)
        newPop := Gui("-Caption", "RobloxEditPopover")
        newPop.BackColor := CLR_CARD_NAVY
        newPop.SetFont("s8 Norm c" CLR_TEXT_MAIN, "Segoe UI")
        newPop.OnEvent("Close", (*) => CloseSidebarPopover())

        ; Column Header Row: Order | Name | GFX | A+T | F1 | Auto | Trash
        newPop.SetFont("s8 Bold c" CLR_TEXT_MUTED)
        newPop.AddText("x10 y8 w46 h16 Center", "Order")
        newPop.AddText("x62 y8 w90 h16", "Name")
        newPop.AddText("x" (popW - 186) " y8 w44 h16 Center", "GFX")
        newPop.AddText("x" (popW - 138) " y8 w28 h16 Center", "A+T")
        newPop.AddText("x" (popW - 106) " y8 w24 h16 Center", "F1")
        newPop.AddText("x" (popW - 78) " y8 w34 h16 Center", "Auto")
        newPop.AddText("x" (popW - 40) " y8 w28 h16 Center", "🗑")
        newPop.SetFont("s8 Norm c" CLR_TEXT_MAIN)

        nameW := popW - 252
        gfxX  := popW - 186
        atX   := popW - 131
        f1X   := popW - 101
        autoX := popW - 69
        delX  := popW - 38

        maxRows := MAX_ACTIVE_ROBLOX + 1
        activeRows := []
        Loop maxRows {
            idx := A_Index
            btnUp   := CreateTintedButton(newPop, 10, 0, 22, 22, "▲", CLR_BG_INPUT, CLR_ACCENT, CLR_TEXT_MAIN, ((i, *) => MoveActiveOrder(i, -1)).Bind(idx))
            btnDown := CreateTintedButton(newPop, 34, 0, 22, 22, "▼", CLR_BG_INPUT, CLR_ACCENT, CLR_TEXT_MAIN, ((i, *) => MoveActiveOrder(i, 1)).Bind(idx))

            nameEdt := newPop.AddEdit("x60 y0 w" nameW " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN)
            nameEdt.OnEvent("Change", ((i, ctrl, *) => (i <= activeWindows.Length ? activeWindows[i].name := ctrl.Value : 0)).Bind(idx, nameEdt))

            gfxBtn := CreateTintedButton(newPop, gfxX, 0, 44, 22, "1 ▼", CLR_BG_INPUT, CLR_ACCENT, CLR_TEXT_MAIN)
            gfxBtn.callback := ((i, b) => OpenGfxSliderPopup(false, i, b)).Bind(idx, gfxBtn)

            chkAT := newPop.AddCheckBox("x" atX " y0 w18 h22")
            chkAT.OnEvent("Click", ((i, ctrl, *) => SetWindowFlagAndSave(i, "farmAltTab", ctrl.Value)).Bind(idx, chkAT))

            chkF1 := newPop.AddCheckBox("x" f1X " y0 w18 h22")
            chkF1.OnEvent("Click", ((i, ctrl, *) => SetWindowFlagAndSave(i, "useF1", ctrl.Value)).Bind(idx, chkF1))

            chkAuto := newPop.AddCheckBox("x" autoX " y0 w18 h22")
            chkAuto.OnEvent("Click", ((i, ctrl, *) => SetWindowFlagAndSave(i, "autoCycle", ctrl.Value)).Bind(idx, chkAuto))

            btnDel := CreateTintedButton(newPop, delX, 0, 26, 22, "✕", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, ((i, *) => MoveToInactive(i)).Bind(idx))

            activeRows.Push({up: btnUp, down: btnDown, edt: nameEdt, gfx: gfxBtn, at: chkAT, f1: chkF1, auto: chkAuto, del: btnDel})
        }

        inactiveRows := []
        Loop MAX_INACTIVE_SLOTS {
            idx := A_Index
            inEdt := newPop.AddEdit("x10 y0 w" (popW - 54) " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MUTED)
            inEdt.OnEvent("Change", ((i, ctrl, *) => (i <= inactiveWindows.Length ? inactiveWindows[i].name := ctrl.Value : 0)).Bind(idx, inEdt))

            btnAdd := CreateTintedButton(newPop, delX, 0, 26, 22, "+", CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, ((i, *) => MoveToActive(i)).Bind(idx))
            inactiveRows.Push({edt: inEdt, add: btnAdd})
        }

        statusBar := newPop.AddText("x10 y0 w" (popW - 20) " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN " Center +0x200", "No Other Windows Found")
        statusBdr := newPop.AddText("x10 y0 w" (popW - 20) " h1 Background" CLR_ACCENT)

        ; Split Screen checkbox (max 2 active Roblox windows) + Horizontal / Vertical dropdown
        splitDiv := newPop.AddText("x10 y0 w" (popW - 20) " h1 Background" CLR_ACCENT)
        chkSplit := newPop.AddCheckBox("x10 y0 w170 h22 Checked" (splitMode ? 1 : 0), " Split Screen (2 max)")
        ddOrient := newPop.AddDropDownList("x" (popW - 118) " y0 w108 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, ["Horizontal", "Vertical"])
        ddOrient.Choose((splitOrientation = "Vertical") ? 2 : 1)
        ddOrient.Enabled := splitMode

        chkSplit.OnEvent("Click", (ctrl, *) => (
            OnToggleEditSplitMode(ctrl.Value = 1, ddOrient)
        ))
        ddOrient.OnEvent("Change", (ctrl, *) => (
            splitOrientation := (ctrl.Value = 2) ? "Vertical" : "Horizontal",
            SaveLayoutSettings()
        ))

        btnApply := CreateTintedButton(newPop, 10, 0, popW - 20, 26, "APPLY CHANGES", CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, (*) => (
            SaveAllWindowCheckboxPrefs(activeWindows),
            SaveAllWindowCheckboxPrefs(inactiveWindows),
            SaveLayoutSettings(),
            CloseActivePopoverAndFocusMain(),
            ApplyLayout()
        ))
        btnApply.lbl.SetFont("s8 Bold")

        bTop    := newPop.AddText("x0 y0 w" popW " h1 Background" CLR_ACCENT)
        bBottom := newPop.AddText("x0 y99 w" popW " h1 Background" CLR_ACCENT)
        bLeft   := newPop.AddText("x0 y0 w1 h100 Background" CLR_ACCENT)
        bRight  := newPop.AddText("x" (popW - 1) " y0 w1 h100 Background" CLR_ACCENT)

        popState := {
            popX: popX, popW: popW, anchorBottomY: anchorBottomY,
            activeRows: activeRows, inactiveRows: inactiveRows,
            statusBar: statusBar, statusBdr: statusBdr,
            splitDiv: splitDiv, chkSplit: chkSplit, ddOrient: ddOrient,
            btnApply: btnApply,
            bTop: bTop, bBottom: bBottom, bLeft: bLeft, bRight: bRight
        }

        popGui := newPop
        PopulateEditTabRows(true)
        if (currentMain && WinExist(currentMain))
            RaiseManagedGroup(currentMain)
        if IsObject(oldPop) {
            try oldPop.Destroy()
        }
    } finally {
        isBuildingPopover := prevBuild
    }
}

PopulateEditTabRows(firstShow := false) {
    global activeWindows, inactiveWindows, popGui, popState
    if (!GetGuiHwnd(popGui) || !popState.HasOwnProp("activeRows"))
        return

    SendMessage(0x000B, 0, 0, popGui.Hwnd) ; WM_SETREDRAW = false
    yPos := 28
    totalRoblox := CountRobloxInList(activeWindows)
    robloxIdx := 0

    for idx, row in popState.activeRows {
        if (idx <= activeWindows.Length) {
            item := activeWindows[idx]
            isLounge := (item.type = "lounge")

            row.up.MoveY(yPos)
            row.down.MoveY(yPos)
            row.edt.Move(, yPos)
            row.del.MoveY(yPos)
            row.edt.Value := item.name

            if (isLounge) {
                row.up.SetEnabled(false)
                row.down.SetEnabled(false)
                row.gfx.SetVisible(false)
                row.at.Visible := false
                row.f1.Visible := false
                row.auto.Visible := false
            } else {
                robloxIdx += 1
                row.up.SetEnabled(robloxIdx > 1)
                row.down.SetEnabled(robloxIdx < totalRoblox)

                row.gfx.MoveY(yPos)
                row.gfx.SetText(item.gfxLevel " ▼")
                row.gfx.SetVisible(true)

                row.at.Move(, yPos)
                row.at.Value := item.farmAltTab ? 1 : 0
                row.at.Visible := true

                row.f1.Move(, yPos)
                row.f1.Value := item.useF1 ? 1 : 0
                row.f1.Visible := true

                row.auto.Move(, yPos)
                row.auto.Value := item.autoCycle ? 1 : 0
                row.auto.Visible := true
            }

            row.up.SetVisible(true)
            row.down.SetVisible(true)
            row.edt.Visible := true
            row.del.SetVisible(true)
            yPos += 26
        } else {
            row.up.SetVisible(false)
            row.down.SetVisible(false)
            row.edt.Visible := false
            row.gfx.SetVisible(false)
            row.at.Visible := false
            row.f1.Visible := false
            row.auto.Visible := false
            row.del.SetVisible(false)
        }
    }

    for idx, row in popState.inactiveRows {
        if (idx <= inactiveWindows.Length) {
            item := inactiveWindows[idx]
            row.edt.Move(, yPos)
            row.edt.Value := item.name
            row.add.MoveY(yPos)

            row.edt.Visible := true
            row.add.SetVisible(true)
            yPos += 26
        } else {
            row.edt.Visible := false
            row.add.SetVisible(false)
        }
    }

    if (inactiveWindows.Length = 0) {
        popState.statusBar.Move(, yPos)
        popState.statusBdr.Move(, yPos + 21)
        popState.statusBar.Visible := true
        popState.statusBdr.Visible := true
        yPos += 26
    } else {
        popState.statusBar.Visible := false
        popState.statusBdr.Visible := false
    }

    yPos += 4
    popState.splitDiv.Move(, yPos)
    yPos += 6
    popState.chkSplit.Move(, yPos)
    popState.ddOrient.Move(, yPos - 1)
    yPos += 28
    popState.btnApply.MoveY(yPos)
    totalH := yPos + 34

    popState.bLeft.Move(, , , totalH)
    popState.bRight.Move(, , , totalH)
    popState.bBottom.Move(, totalH - 1)

    popY := popState.anchorBottomY - totalH
    SendMessage(0x000B, 1, 0, popGui.Hwnd) ; WM_SETREDRAW = true

    if (firstShow) {
        popGui.Show("x" popState.popX " y" popY " w" popState.popW " h" totalH)
    } else {
        popGui.Move(popState.popX, popY, popState.popW, totalH)
        WinRedraw(popGui.Hwnd)
    }
}

SetWindowFlagAndSave(i, field, val) {
    global activeWindows
    if (i < 1 || i > activeWindows.Length)
        return
    activeWindows[i].%field% := (val != 0)
    SaveWindowCheckboxPrefs(activeWindows[i])
}

MoveActiveOrder(idx, offset) {
    global activeWindows
    if (idx < 1 || idx > activeWindows.Length || activeWindows[idx].type = "lounge")
        return

    step := (offset > 0) ? 1 : -1
    targetIdx := idx + step
    while (targetIdx >= 1 && targetIdx <= activeWindows.Length && activeWindows[targetIdx].type = "lounge") {
        targetIdx += step
    }

    if (targetIdx < 1 || targetIdx > activeWindows.Length)
        return

    temp := activeWindows[idx]
    activeWindows[idx] := activeWindows[targetIdx]
    activeWindows[targetIdx] := temp
    PopulateEditTabRows(false)
}

MoveToInactive(idx) {
    global activeWindows, inactiveWindows
    if (idx < 1 || idx > activeWindows.Length)
        return
    item := activeWindows.RemoveAt(idx)
    inactiveWindows.Push(item)
    if WinExist(item.hwnd) {
        WinSetStyle("+0xC40000", item.hwnd)
        DllCall("SetWindowPos", "Ptr", item.hwnd, "Ptr", 0, "Int", 120, "Int", 120, "Int", 800, "Int", 600, "UInt", 0x0434)
    }
    PopulateEditTabRows(false)
}

MoveToActive(idx) {
    global activeWindows, inactiveWindows, MAX_ACTIVE_ROBLOX, splitMode
    if (idx < 1 || idx > inactiveWindows.Length)
        return

    item := inactiveWindows[idx]
    if (item.type = "lounge" && HasLoungeInList(activeWindows))
        return
    maxRoblox := splitMode ? 2 : MAX_ACTIVE_ROBLOX
    if (item.type = "roblox" && CountRobloxInList(activeWindows) >= maxRoblox)
        return

    inactiveWindows.RemoveAt(idx)
    activeWindows.Push(item)
    PopulateEditTabRows(false)
}

OnToggleEditSplitMode(enabled, ddOrient) {
    global splitMode, activeWindows, inactiveWindows
    splitMode := enabled
    ddOrient.Enabled := enabled
    if (enabled) {
        ; Enforce max 2 active Roblox windows in Split Screen mode
        seenRoblox := 0
        i := 1
        while (i <= activeWindows.Length) {
            if (activeWindows[i].type = "roblox") {
                seenRoblox += 1
                if (seenRoblox > 2) {
                    removed := activeWindows.RemoveAt(i)
                    inactiveWindows.Push(removed)
                    continue
                }
            }
            i += 1
        }
    }
    SaveLayoutSettings()
    PopulateEditTabRows(false)
}

; ------------------------------------------------------------------------------
; TAB 2 (M): CUSTOM MACROS (GROUPED BY FOLDER IN custom-macro\<folder>\*.ahk)
; ------------------------------------------------------------------------------
BuildMacrosTabPopover() {
    global customMacros, CUSTOM_MACRO_DIR
    global popGui, popState, isBuildingPopover, currentMain
    global CLR_CARD_NAVY, CLR_BG_INPUT, CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, CLR_TEXT_MUTED
    global CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT

    prevBuild := isBuildingPopover
    isBuildingPopover := true
    try {
        CloseGfxPopup()
        OnMessage(0x0100, OnChatKeyDown, 0)
        oldPop := popGui

        ScanCustomMacros()
        GetSidebarPopoverGeometry(&popX, &popW, &anchorBottomY)

        newPop := Gui("-Caption", "RobloxCustomMacrosPopover")
        newPop.BackColor := CLR_CARD_NAVY
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN, "Segoe UI")
        newPop.OnEvent("Close", (*) => CloseSidebarPopover())

        ; Header + Refresh + Close
        newPop.SetFont("s8 Bold c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y10 w" (popW - 118) " h20 +0x200", "CUSTOM MACROS")
        btnRef := CreateTintedButton(newPop, popW - 100, 8, 62, 22, "Refresh", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => BuildMacrosTabPopover())
        btnRef.lbl.SetFont("s8 Bold")
        btnClose := CreateTintedButton(newPop, popW - 34, 8, 22, 22, "✕", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, (*) => CloseActivePopoverAndFocusMain())
        btnClose.lbl.SetFont("s8 Bold")

        y := 34
        newPop.AddText("x12 y" y " w" (popW - 24) " h1 Background" CLR_ACCENT)
        y += 8

        ; Group macros by folder category
        folders := []
        folderMap := Map()
        for mIdx, m in customMacros {
            if !folderMap.Has(m.folder) {
                folderMap[m.folder] := []
                folders.Push(m.folder)
            }
            folderMap[m.folder].Push(mIdx)
        }

        if (customMacros.Length = 0) {
            newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
            newPop.AddText("x12 y" y " w" (popW - 24) " h36 Center +0x200", "No .ahk scripts found in custom-macro\<folder>\")
            y += 42
        } else {
            for fName in folders {
                newPop.SetFont("s8 Bold c" CLR_ACCENT)
                newPop.AddText("x12 y" y " w" (popW - 24) " h18 +0x200", "[" StrUpper(fName) "]")
                y += 20

                for mIdx in folderMap[fName] {
                    m := customMacros[mIdx]
                    isRun := IsMacroRunning(m)
                    newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)
                    chk := newPop.AddCheckBox("x20 y" y " w" (popW - 58) " h22 Checked" (m.enabled ? 1 : 0), " " m.name)
                    dot := newPop.AddText("x" (popW - 30) " y" y " w18 h22 Center +0x200 c" (isRun ? CLR_GREEN_TXT : CLR_TEXT_MUTED), isRun ? "●" : "○")
                    chk.OnEvent("Click", ((i, ctrl, d, *) => ToggleCustomMacroFromTab(i, ctrl.Value = 1, d)).Bind(mIdx, chk, dot))
                    y += 24
                }
                y += 6
            }
        }

        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y" y " w" (popW - 24) " h18 +0x200", 'API: #Include "..\_rm_api.ahk"  ->  RM_NextWindow()')
        y += 24

        totalH := y + 8
        popY := anchorBottomY - totalH

        ; Outer #315EFD border
        newPop.AddText("x0 y0 w" popW " h1 Background" CLR_ACCENT)
        newPop.AddText("x0 y" (totalH - 1) " w" popW " h1 Background" CLR_ACCENT)
        newPop.AddText("x0 y0 w1 h" totalH " Background" CLR_ACCENT)
        newPop.AddText("x" (popW - 1) " y0 w1 h" totalH " Background" CLR_ACCENT)

        popState := {}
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

ToggleCustomMacroFromTab(idx, enabled, dotCtrl) {
    global customMacros, CLR_GREEN_TXT, CLR_TEXT_MUTED
    if (idx < 1 || idx > customMacros.Length)
        return
    m := customMacros[idx]
    m.enabled := enabled
    SaveMacroEnabled(m)
    if (enabled)
        StartCustomMacro(m)
    else
        StopCustomMacro(m)

    isRun := IsMacroRunning(m)
    try {
        dotCtrl.Value := isRun ? "●" : "○"
        dotCtrl.Opt("c" (isRun ? CLR_GREEN_TXT : CLR_TEXT_MUTED))
        dotCtrl.Redraw()
    }
}