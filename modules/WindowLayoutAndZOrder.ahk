; ==============================================================================
; FOCUS MONITOR, Z-ORDER GROUPING, OVERLAY CHROME, TIMERS & LAYOUT ENGINE
; ==============================================================================

MonitorFocus() {
    global labelPool, timerPool, labelsVisible, chromeVisible, cursorLocked, isSwapping, isBuildingPopover, USE_CURSOR_LOCK
    global activeWindows, dockGui, botDockGui, exitGui, popGui, gfxPopGui, initGui, arrangeGui, currentMain, wasGroupFocused, lastRaisedFg, showWindowTimers

    if (isSwapping || isBuildingPopover || GetGuiHwnd(initGui) || GetGuiHwnd(arrangeGui))
        return

    ; Hide all overlays immediately if no managed Roblox window is on the active virtual desktop
    if (activeWindows.Length > 0 && !IsAnyManagedRobloxOnCurrentDesktop()) {
        if (popHwnd := GetGuiHwnd(popGui))
            CloseSidebarPopover()
        if (chromeVisible)
            SetOverlayChromeVisible(false)
        if (labelsVisible && (labelPool.Length > 0 || timerPool.Length > 0)) {
            for item in labelPool {
                if GetGuiHwnd(item.gui)
                    item.gui.Hide()
            }
            for item in timerPool {
                if GetGuiHwnd(item.gui)
                    item.gui.Hide()
            }
            labelsVisible := false
        }
        lastRaisedFg := 0
        wasGroupFocused := false
        return
    }

    fgHwnd   := WinActive("A")
    if (!fgHwnd)
        return
    popHwnd  := GetGuiHwnd(popGui)
    gfxHwnd  := GetGuiHwnd(gfxPopGui)
    dockHwnd := GetGuiHwnd(dockGui)
    botHwnd  := GetGuiHwnd(botDockGui)
    exitHwnd := GetGuiHwnd(exitGui)

    fgClass := ""
    try fgClass := WinGetClass(fgHwnd)

    ; Don't tear down overlays or lose Z-order state while Windows Alt+Tab switcher is transiently open
    if (fgClass = "XamlExplorerHostIslandWindow" || fgClass = "MultitaskingViewFrame" || fgClass = "TaskSwitcherWnd")
        return

    isManagedWindow := (fgHwnd && IsHwndInList(fgHwnd, activeWindows))
    isChrome        := (fgHwnd && ((dockHwnd && fgHwnd = dockHwnd) || (botHwnd && fgHwnd = botHwnd) || (exitHwnd && fgHwnd = exitHwnd)))
    isPopover       := (fgHwnd && ((popHwnd && fgHwnd = popHwnd) || (gfxHwnd && fgHwnd = gfxHwnd) || fgClass = "ComboLBox"))
    isGroupFocused  := (isManagedWindow || isChrome || isPopover)

    ; Reset switch timer while actively focused on a Roblox window
    if (isManagedWindow)
        MarkWindowSwitched(fgHwnd)

    ; 1. Show/Hide floating dock, exit button, popups, thin dividers, title badges, and timers
    ;    (Show overlays BEFORE RaiseManagedGroup so only visible windows are stacked above topManagedHwnd)
    if (isGroupFocused) {
        if (!chromeVisible)
            SetOverlayChromeVisible(true)
        if (!labelsVisible && (labelPool.Length > 0 || timerPool.Length > 0)) {
            for item in labelPool {
                if GetGuiHwnd(item.gui)
                    item.gui.Show("NoActivate")
            }
            if (showWindowTimers) {
                for item in timerPool {
                    if GetGuiHwnd(item.gui)
                        item.gui.Show("NoActivate")
                }
            }
            labelsVisible := true
        }
        if (showWindowTimers)
            UpdateWindowTimers()
    } else {
        if (popHwnd)
            CloseSidebarPopover()
        if (chromeVisible)
            SetOverlayChromeVisible(false)
        if (labelsVisible && (labelPool.Length > 0 || timerPool.Length > 0)) {
            for item in labelPool {
                if GetGuiHwnd(item.gui)
                    item.gui.Hide()
            }
            for item in timerPool {
                if GetGuiHwnd(item.gui)
                    item.gui.Hide()
            }
            labelsVisible := false
        }
    }

    ; 2. Keep GUI elements and managed windows grouped in normal Z-order (never AlwaysOnTop)
    if (isGroupFocused && activeWindows.Length > 0) {
        topManagedHwnd := isManagedWindow ? fgHwnd : (currentMain ? currentMain : activeWindows[1].hwnd)
        if (!wasGroupFocused || (isManagedWindow && fgHwnd != lastRaisedFg)) {
            RaiseManagedGroup(topManagedHwnd)
            lastRaisedFg := topManagedHwnd
        }
    } else {
        lastRaisedFg := 0
    }
    wasGroupFocused := isGroupFocused

    ; 3. Preserved Cursor Lock logic (active only when USE_CURSOR_LOCK := true)
    if (USE_CURSOR_LOCK && cursorLocked) {
        if (isManagedWindow && !GetKeyState("RButton", "P")) {
            LockCursorToWindow(fgHwnd)
        } else {
            UnlockCursor()
        }
    }
}

; Stacks GUI controls and managed windows together in normal Z-order (no AlwaysOnTop)
RaiseManagedGroup(topHwnd) {
    global activeWindows, splitMode, splitScreen1Hwnd, splitScreen2Hwnd
    global dockGui, botDockGui, exitGui, divVGui, divHGui, divSplitGui, labelPool, timerPool, popGui, gfxPopGui

    orderedHwnds := []

    ; 1. Active popups (if open & visible) sit above the dock and game windows in normal Z-order
    for g in [gfxPopGui, popGui] {
        if ((h := GetGuiHwnd(g)) && DllCall("IsWindowVisible", "Ptr", h, "Int"))
            orderedHwnds.Push(h)
    }

    ; 2. Floating dock, exit button, click-through badges, timers, and divider lines (visible only)
    for g in [dockGui, botDockGui, exitGui, divVGui, divHGui, divSplitGui] {
        if ((h := GetGuiHwnd(g)) && DllCall("IsWindowVisible", "Ptr", h, "Int"))
            orderedHwnds.Push(h)
    }
    for entry in labelPool {
        if ((h := GetGuiHwnd(entry.gui)) && DllCall("IsWindowVisible", "Ptr", h, "Int"))
            orderedHwnds.Push(h)
    }
    for entry in timerPool {
        if ((h := GetGuiHwnd(entry.gui)) && DllCall("IsWindowVisible", "Ptr", h, "Int"))
            orderedHwnds.Push(h)
    }

    ; 3. Active Roblox / Lounge windows right behind the overlay controls
    if (topHwnd && WinExist(topHwnd))
        orderedHwnds.Push(topHwnd)

    if (splitMode) {
        for hwnd in [splitScreen1Hwnd, splitScreen2Hwnd] {
            if (hwnd && hwnd != topHwnd && WinExist(hwnd))
                orderedHwnds.Push(hwnd)
        }
    }

    for item in activeWindows {
        if (item.hwnd != topHwnd && !IsHwndInArray(item.hwnd, orderedHwnds) && WinExist(item.hwnd))
            orderedHwnds.Push(item.hwnd)
    }

    prevHwnd := 0 ; HWND_TOP (normal Z-order layer, never HWND_TOPMOST)
    for hwnd in orderedHwnds {
        ; 0x0213 = SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOOWNERZORDER
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", prevHwnd, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0213)
        prevHwnd := hwnd
    }
}

DefaultRobloxName(index) {
    return (index = 1) ? "Main" : "Alt" (index - 1)
}

NextAvailableRobloxName(list1, list2 := "") {
    used := Map()
    for item in list1 {
        if (item.type = "roblox")
            used[StrLower(Trim(item.name))] := true
    }
    if IsObject(list2) {
        for item in list2 {
            if (item.type = "roblox")
                used[StrLower(Trim(item.name))] := true
        }
    }
    if !used.Has("main")
        return "Main"
    n := 1
    while used.Has("alt" n)
        n += 1
    return "Alt" n
}

DiscoverAllTargetWindows() {
    candidates := []
    nowTick := A_TickCount

    ; 1. All visible Roblox client windows (up to 5 active in 1-Main + 4-Bottom grid)
    for index, hwnd in WinGetList("ahk_exe RobloxPlayerBeta.exe") {
        cand := {
            hwnd: hwnd,
            name: DefaultRobloxName(index),
            type: "roblox",
            farmAltTab: false,
            useF1: true,
            autoCycle: true,
            gfxLevel: 1,
            lastSwitchTick: nowTick
        }
        LoadWindowCheckboxPrefs(cand)
        candidates.Push(cand)
    }

    ; 2. Discord "Lounge" Pop-Out window (prefers smaller popped-out window if multiple match)
    loungeMatches := []
    for hwnd in WinGetList("ahk_exe Discord.exe") {
        try {
            if !(WinGetStyle(hwnd) & 0x10000000) ; Skip hidden helper windows
                continue
            title := WinGetTitle(hwnd)
            if (title != "" && InStr(title, "Lounge")) {
                WinGetPos(, , &ww, &wh, hwnd)
                loungeMatches.Push({hwnd: hwnd, area: ww * wh})
            }
        }
    }

    if (loungeMatches.Length > 0) {
        best := loungeMatches[1]
        for m in loungeMatches {
            if (m.area < best.area)
                best := m
        }
        candidates.Push({
            hwnd: best.hwnd,
            name: "Lounge",
            type: "lounge",
            farmAltTab: false,
            useF1: false,
            autoCycle: false,
            gfxLevel: 1,
            lastSwitchTick: nowTick
        })
    }

    return candidates
}

HasLoungeInList(list) {
    for item in list {
        if (item.type = "lounge")
            return true
    }
    return false
}

CountRobloxInList(list) {
    cnt := 0
    for item in list {
        if (item.type = "roblox")
            cnt += 1
    }
    return cnt
}

GetLayoutMetrics(&left, &top, &totalW, &totalH, &mainW, &sideW, &mainH, &bottomY, &bottomH) {
    MonitorGetWorkArea(1, &left, &top, &right, &bottom)
    totalW := right - left
    totalH := bottom - top
    mainW := Round(totalW * 0.95)
    sideW := totalW - mainW
    mainH := Round(totalH * 0.80)
    bottomY := top + mainH
    bottomH := totalH - mainH
}

UpdateSplitDividerGeometry(left, top, mainW, mainH) {
    global divSplitGui, splitMode, splitOrientation
    if !GetGuiHwnd(divSplitGui)
        return
    if (splitOrientation = "Vertical") {
        divSplitGui.Move(left + (mainW // 2), top, 1, mainH)
    } else {
        divSplitGui.Move(left, top + (mainH // 2), mainW, 1)
    }
    if (splitMode)
        divSplitGui.Show("NoActivate")
    else
        divSplitGui.Hide()
}

ShowOverlayChrome() {
    global dockGui, botDockGui, exitGui, divVGui, divHGui, divSplitGui, chromeBounds, chromeVisible
    global dockTabs, splitMode, splitOrientation, CLR_BG_DARK, CLR_BG_PANEL, CLR_ACCENT

    GetLayoutMetrics(&left, &top, &totalW, &totalH, &mainW, &sideW, &mainH, &bottomY, &bottomH)
    chromeVisible := true

    if (GetGuiHwnd(dockGui) && GetGuiHwnd(botDockGui)
        && chromeBounds.x = left && chromeBounds.y = top && chromeBounds.w = totalW && chromeBounds.h = totalH) {
        if GetGuiHwnd(divVGui)
            divVGui.Show("NoActivate")
        if GetGuiHwnd(divHGui)
            divHGui.Show("NoActivate")
        UpdateSplitDividerGeometry(left, top, mainW, mainH)
        dockGui.Show("NoActivate")
        botDockGui.Show("NoActivate")
        UpdateDockTabStyles()
        return
    }

    DestroyOverlayChrome()

    ; Thin #315EFD click-through divider lines (normal Z-order, no AlwaysOnTop)
    divVGui := Gui("-Caption +ToolWindow +E0x20 +E0x08000000")
    divVGui.BackColor := CLR_ACCENT
    divVGui.Show("x" (left + mainW) " y" top " w2 h" mainH " NoActivate")

    divHGui := Gui("-Caption +ToolWindow +E0x20 +E0x08000000")
    divHGui.BackColor := CLR_ACCENT
    divHGui.Show("x" left " y" bottomY " w" totalW " h1 NoActivate")

    divSplitGui := Gui("-Caption +ToolWindow +E0x20 +E0x08000000")
    divSplitGui.BackColor := CLR_ACCENT
    if (splitOrientation = "Vertical")
        divSplitGui.Show("x" (left + (mainW // 2)) " y" top " w1 h" mainH " " (splitMode ? "NoActivate" : "Hide"))
    else
        divSplitGui.Show("x" left " y" (top + (mainH // 2)) " w" mainW " h1 " (splitMode ? "NoActivate" : "Hide"))

    ; Right Vertical Sidebar Dock (Top group: ✕, ✎, ⏱ | Bottom group: M, 💬)
    pad := 4
    gap := 4
    btnSize := Min(80, Max(40, sideW - 2 - (pad * 2)))
    dockX := left + mainW + 2 + ((sideW - 2 - btnSize) // 2)

    topDockH := (btnSize * 3) + (gap * 2)
    dockGui := Gui("-Caption +ToolWindow +E0x08000000", "RobloxSidebarTopDock")
    dockGui.BackColor := CLR_BG_DARK
    dockGui.SetFont("s13 Bold", "Segoe UI")

    btnExit := CreateTintedButton(dockGui, 0, 0, btnSize, btnSize, "✕", CLR_BG_PANEL, CLR_ACCENT, CLR_ACCENT, (*) => CloseAll())
    btnEdit := CreateTintedButton(dockGui, 0, btnSize + gap, btnSize, btnSize, "✎", CLR_BG_PANEL, CLR_ACCENT, CLR_ACCENT, (*) => ToggleSidebarTab("edit"))
    btnAuto := CreateTintedButton(dockGui, 0, (btnSize + gap) * 2, btnSize, btnSize, "⏱", CLR_BG_PANEL, CLR_ACCENT, CLR_ACCENT, (*) => ToggleSidebarTab("auto"))
    btnExit.lbl.SetFont("s16 Bold")
    btnEdit.lbl.SetFont("s15 Bold")
    btnAuto.lbl.SetFont("s14 Bold")
    dockGui.Show("x" dockX " y" (top + pad) " w" btnSize " h" topDockH " NoActivate")

    botDockH := (btnSize * 2) + gap
    botDockY := bottomY - botDockH - pad
    botDockGui := Gui("-Caption +ToolWindow +E0x08000000", "RobloxSidebarBotDock")
    botDockGui.BackColor := CLR_BG_DARK
    botDockGui.SetFont("s13 Bold", "Segoe UI")

    btnMacros := CreateTintedButton(botDockGui, 0, 0, btnSize, btnSize, "M", CLR_BG_PANEL, CLR_ACCENT, CLR_ACCENT, (*) => ToggleSidebarTab("macros"))
    btnChat   := CreateTintedButton(botDockGui, 0, btnSize + gap, btnSize, btnSize, "💬", CLR_BG_PANEL, CLR_ACCENT, CLR_ACCENT, (*) => ToggleSidebarTab("chat"))
    btnMacros.lbl.SetFont("s15 Bold")
    btnChat.lbl.SetFont("s14 Bold")
    botDockGui.Show("x" dockX " y" botDockY " w" btnSize " h" botDockH " NoActivate")

    dockTabs := {edit: btnEdit, auto: btnAuto, macros: btnMacros, chat: btnChat}
    UpdateDockTabStyles()

    chromeBounds := {x: left, y: top, w: totalW, h: totalH}
}

SetOverlayChromeVisible(vis) {
    global dockGui, botDockGui, exitGui, divVGui, divHGui, divSplitGui, chromeVisible, splitMode
    chromeVisible := vis

    if (vis) {
        if GetGuiHwnd(divVGui)
            divVGui.Show("NoActivate")
        if GetGuiHwnd(divHGui)
            divHGui.Show("NoActivate")
        if (GetGuiHwnd(divSplitGui) && splitMode)
            divSplitGui.Show("NoActivate")
        if GetGuiHwnd(dockGui)
            dockGui.Show("NoActivate")
        if GetGuiHwnd(botDockGui)
            botDockGui.Show("NoActivate")
        if GetGuiHwnd(exitGui)
            exitGui.Show("NoActivate")
    } else {
        if GetGuiHwnd(divVGui)
            divVGui.Hide()
        if GetGuiHwnd(divHGui)
            divHGui.Hide()
        if GetGuiHwnd(divSplitGui)
            divSplitGui.Hide()
        if GetGuiHwnd(dockGui)
            dockGui.Hide()
        if GetGuiHwnd(botDockGui)
            botDockGui.Hide()
        if GetGuiHwnd(exitGui)
            exitGui.Hide()
    }
}

DestroyOverlayChrome() {
    global dockGui, botDockGui, exitGui, divVGui, divHGui, divSplitGui, dockTabs, chromeBounds
    for g in [dockGui, botDockGui, exitGui, divVGui, divHGui, divSplitGui] {
        if IsObject(g) {
            try g.Destroy()
        }
    }
    dockGui := ""
    botDockGui := ""
    exitGui := ""
    divVGui := ""
    divHGui := ""
    divSplitGui := ""
    dockTabs := {}
    chromeBounds := {x: -1, y: -1, w: -1, h: -1}
}

UpdateDockTabStyles() {
    global dockTabs, activeTab, CLR_BG_PANEL, CLR_CARD_NAVY, CLR_ACCENT, CLR_TEXT_MAIN
    if (!dockTabs.HasOwnProp("edit"))
        return

    dockTabs.edit.SetColors(activeTab = "edit" ? CLR_CARD_NAVY : CLR_BG_PANEL, CLR_ACCENT, activeTab = "edit" ? CLR_TEXT_MAIN : CLR_ACCENT)
    dockTabs.auto.SetColors(activeTab = "auto" ? CLR_CARD_NAVY : CLR_BG_PANEL, CLR_ACCENT, activeTab = "auto" ? CLR_TEXT_MAIN : CLR_ACCENT)
    dockTabs.macros.SetColors(activeTab = "macros" ? CLR_CARD_NAVY : CLR_BG_PANEL, CLR_ACCENT, activeTab = "macros" ? CLR_TEXT_MAIN : CLR_ACCENT)
    dockTabs.chat.SetColors(activeTab = "chat" ? CLR_CARD_NAVY : CLR_BG_PANEL, CLR_ACCENT, activeTab = "chat" ? CLR_TEXT_MAIN : CLR_ACCENT)
}

FormatSwitchElapsed(elapsedSec, &textOut, &colorOut) {
    global timerWhiteMaxMin, timerBlueMaxMin
    if (elapsedSec < 60)
        textOut := elapsedSec "s ago"
    else
        textOut := (elapsedSec // 60) "m ago"

    whiteMaxSec := Round(timerWhiteMaxMin * 60)
    blueMaxSec  := Round(timerBlueMaxMin * 60)

    if (elapsedSec < whiteMaxSec)
        colorOut := "FFFFFF" ; White
    else if (elapsedSec < blueMaxSec)
        colorOut := "4D8BFF" ; Blue
    else
        colorOut := "FF4D4D" ; Red
}

UpdateWindowTimers(forceRedraw := false) {
    global timerPool, labelsVisible, showWindowTimers
    if (!labelsVisible || !showWindowTimers || timerPool.Length = 0)
        return

    nowTick := A_TickCount
    for entry in timerPool {
        if (!GetGuiHwnd(entry.gui))
            continue

        item := GetWindowItemByHwnd(entry.hwnd)
        elapsedSec := IsObject(item) ? Max(0, (nowTick - item.lastSwitchTick) // 1000) : 0
        FormatSwitchElapsed(elapsedSec, &newText, &newColor)

        if (forceRedraw || newText != entry.lastText) {
            entry.txt.Value := newText
            entry.lastText := newText
        }
        if (forceRedraw || newColor != entry.lastColor) {
            entry.txt.Opt("c" newColor)
            entry.txt.Redraw()
            entry.lastColor := newColor
        }
    }
}

UpdateLabels(positions) {
    global labelPool, timerPool, labelsVisible, showWindowTimers, CLR_BG_DARK, CLR_ACCENT, CLR_TEXT_MAIN
    labelsVisible := true

    ; 1. Bottom-Left Title Badges (all active windows)
    while (labelPool.Length > positions.Length) {
        removed := labelPool.Pop()
        if IsObject(removed.gui) {
            try removed.gui.Destroy()
        }
    }

    for idx, item in positions {
        bx := item.x + 6
        by := item.y + item.h - 24

        if (idx <= labelPool.Length && GetGuiHwnd(labelPool[idx].gui) && labelPool[idx].name = item.name) {
            labelPool[idx].gui.Move(bx, by)
            labelPool[idx].gui.Show("NoActivate")
        } else {
            if (idx <= labelPool.Length && IsObject(labelPool[idx].gui)) {
                try labelPool[idx].gui.Destroy()
            }

            lblGui := Gui("-Caption +ToolWindow +E0x20 +E0x08000000")
            lblGui.BackColor := CLR_BG_DARK
            lblGui.SetFont("s9 Bold c" CLR_TEXT_MAIN, "Segoe UI")
            lblGui.AddText("x0 y0 w3 h22 Background" CLR_ACCENT)
            lblGui.AddText("x8 y2", item.name)
            lblGui.Show("x" bx " y" by " AutoSize NoActivate")

            entry := {gui: lblGui, name: item.name}
            if (idx <= labelPool.Length)
                labelPool[idx] := entry
            else
                labelPool.Push(entry)
        }
    }

    ; 2. Top-Right Last-Switched Timer Badges (Roblox windows only)
    robloxSlots := []
    for item in positions {
        if (item.type = "roblox")
            robloxSlots.Push(item)
    }

    while (timerPool.Length > robloxSlots.Length) {
        removed := timerPool.Pop()
        if IsObject(removed.gui) {
            try removed.gui.Destroy()
        }
    }

    badgeW := 62
    badgeH := 20
    nowTick := A_TickCount

    for idx, item in robloxSlots {
        tx := item.x + item.w - badgeW - 6
        ty := item.y + 6

        winObj := GetWindowItemByHwnd(item.hwnd)
        elapsedSec := IsObject(winObj) ? Max(0, (nowTick - winObj.lastSwitchTick) // 1000) : 0
        FormatSwitchElapsed(elapsedSec, &initText, &initColor)

        if (idx <= timerPool.Length && GetGuiHwnd(timerPool[idx].gui)) {
            timerPool[idx].hwnd := item.hwnd
            timerPool[idx].gui.Move(tx, ty, badgeW, badgeH)
            if (showWindowTimers)
                timerPool[idx].gui.Show("NoActivate")
            else
                timerPool[idx].gui.Hide()
        } else {
            if (idx <= timerPool.Length && IsObject(timerPool[idx].gui)) {
                try timerPool[idx].gui.Destroy()
            }

            tGui := Gui("-Caption +ToolWindow +E0x20 +E0x08000000")
            tGui.BackColor := "000000"
            tGui.SetFont("s8 Bold c" initColor, "Segoe UI")
            tTxt := tGui.AddText("x0 y0 w" badgeW " h" badgeH " Center +0x200", initText)
            tGui.Show("x" tx " y" ty " w" badgeW " h" badgeH (showWindowTimers ? " NoActivate" : " Hide"))

            tEntry := {gui: tGui, txt: tTxt, hwnd: item.hwnd, lastText: initText, lastColor: initColor}
            if (idx <= timerPool.Length)
                timerPool[idx] := tEntry
            else
                timerPool.Push(tEntry)
        }
    }

    if (showWindowTimers)
        UpdateWindowTimers(true)
}

ApplyLayout(skipRaise := false) {
    global activeWindows, inactiveWindows, currentMain, MAX_ACTIVE_ROBLOX, lastRaisedFg
    global splitMode, splitOrientation, splitScreen1Hwnd, splitScreen2Hwnd

    activeWindows := FilterValidWindows(activeWindows)
    inactiveWindows := FilterValidWindows(inactiveWindows)

    GetLayoutMetrics(&left, &top, &totalW, &totalH, &mainW, &sideW, &mainH, &bottomY, &bottomH)
    ShowOverlayChrome()
    labelPositions := []
    subW := totalW // 5 ; 5 equal columns across full 100% width x 20% height (Alt1–Alt4 + Lounge)

    ; SPLIT SCREEN MODE: max 2 active Roblox windows (Horizontal = top/bottom, Vertical = left/right)
    if (splitMode) {
        splitRoblox := []
        for item in activeWindows {
            if (item.type = "roblox" && WinExist(item.hwnd)) {
                splitRoblox.Push(item)
                if (splitRoblox.Length >= 2)
                    break
            }
        }
        if (splitRoblox.Length >= 2) {
            splitScreen1Hwnd := splitRoblox[1].hwnd
            splitScreen2Hwnd := splitRoblox[2].hwnd
            if (splitOrientation = "Vertical") {
                leftHalfW := mainW // 2
                rightHalfW := mainW - leftHalfW - 1
                SetBorderlessBounds(splitScreen1Hwnd, left, top, leftHalfW, mainH)
                SetBorderlessBounds(splitScreen2Hwnd, left + leftHalfW + 1, top, rightHalfW, mainH)
                labelPositions.Push({hwnd: splitScreen1Hwnd, type: "roblox", x: left, y: top, w: leftHalfW, h: mainH, name: splitRoblox[1].name})
                labelPositions.Push({hwnd: splitScreen2Hwnd, type: "roblox", x: left + leftHalfW + 1, y: top, w: rightHalfW, h: mainH, name: splitRoblox[2].name})
            } else {
                topHalfH := mainH // 2
                botHalfH := mainH - topHalfH - 1
                SetBorderlessBounds(splitScreen1Hwnd, left, top, mainW, topHalfH)
                SetBorderlessBounds(splitScreen2Hwnd, left, top + topHalfH + 1, mainW, botHalfH)
                labelPositions.Push({hwnd: splitScreen1Hwnd, type: "roblox", x: left, y: top, w: mainW, h: topHalfH, name: splitRoblox[1].name})
                labelPositions.Push({hwnd: splitScreen2Hwnd, type: "roblox", x: left, y: top + topHalfH + 1, w: mainW, h: botHalfH, name: splitRoblox[2].name})
            }
            currentMain := splitScreen1Hwnd

            for item in activeWindows {
                if (item.type = "lounge" && WinExist(item.hwnd)) {
                    lx := left + (4 * subW)
                    lw := totalW - (4 * subW)
                    SetBorderlessBounds(item.hwnd, lx, bottomY + 1, lw, bottomH - 1)
                    labelPositions.Push({hwnd: item.hwnd, type: "lounge", x: lx, y: bottomY + 1, w: lw, h: bottomH - 1, name: item.name})
                    break
                }
            }

            UpdateLabels(labelPositions)
            if (!skipRaise) {
                RaiseManagedGroup(splitScreen1Hwnd)
                lastRaisedFg := splitScreen1Hwnd
            }
            return
        }
        splitMode := false
        UpdateSplitDividerGeometry(left, top, mainW, mainH)
    }

    ; STANDARD MODE: 90%x80% Main + full-width 20% bottom strip (Alt1 | Alt2 | Alt3 | Alt4 | Lounge)
    robloxCount := 0
    for item in activeWindows {
        hwnd := item.hwnd

        if (item.type = "lounge") {
            x := left + (4 * subW)
            y := bottomY + 1
            w := totalW - (4 * subW)
            h := bottomH - 1
        } else {
            robloxCount += 1
            if (robloxCount > MAX_ACTIVE_ROBLOX)
                break

            if (robloxCount = 1) {
                currentMain := hwnd
                x := left, y := top, w := mainW, h := mainH
            } else {
                slotIdx := robloxCount - 2 ; 0, 1, 2, 3 (each 20% width x 20% height)
                x := left + (slotIdx * subW)
                y := bottomY + 1
                w := subW
                h := bottomH - 1
            }
        }

        SetBorderlessBounds(hwnd, x, y, w, h)
        labelPositions.Push({hwnd: hwnd, type: item.type, x: x, y: y, w: w, h: h, name: item.name})
    }

    UpdateLabels(labelPositions)
    if (!skipRaise && activeWindows.Length > 0) {
        topHwnd := currentMain ? currentMain : activeWindows[1].hwnd
        RaiseManagedGroup(topHwnd)
        lastRaisedFg := topHwnd
    }
}

SetBorderlessBounds(hwnd, x, y, w, h) {
    if (!hwnd || !WinExist(hwnd))
        return
    if (WinGetStyle(hwnd) & 0xC40000) {
        WinSetStyle("-0xC40000", hwnd)
        swpFlags := 0x0434 ; SWP_NOSENDCHANGING | SWP_FRAMECHANGED | SWP_NOACTIVATE | SWP_NOZORDER
    } else {
        try {
            WinGetPos(&cx, &cy, &cw, &ch, hwnd)
            if (cx = x && cy = y && cw = w && ch = h)
                return
        }
        swpFlags := 0x0414 ; SWP_NOSENDCHANGING | SWP_NOACTIVATE | SWP_NOZORDER
    }
    DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", swpFlags)
}