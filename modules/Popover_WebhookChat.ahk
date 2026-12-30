; ==============================================================================
; TAB 3: DISCORD WEBHOOK CHAT & SAVED WEBHOOKS LIST (ADD / EDIT / DELETE)
; ==============================================================================

LoadSavedWebhooks() {
    global savedWebhooks, selectedWebhookIdx, CONFIG_INI, MAX_SAVED_WEBHOOKS
    savedWebhooks := []

    cnt := Integer(IniRead(CONFIG_INI, "Webhooks", "Count", "0"))
    if (cnt > 0) {
        Loop Min(cnt, MAX_SAVED_WEBHOOKS) {
            i := A_Index
            lbl := IniRead(CONFIG_INI, "Webhooks", "Label" i, "Webhook " i)
            url := IniRead(CONFIG_INI, "Webhooks", "Url" i, "")
            usr := IniRead(CONFIG_INI, "Webhooks", "User" i, "")
            if (url != "")
                savedWebhooks.Push({label: lbl, url: url, username: usr})
        }
        selectedWebhookIdx := Integer(IniRead(CONFIG_INI, "Webhooks", "Selected", "1"))
    } else {
        ; Migrate legacy single webhook if present
        legacyUrl := IniRead(CONFIG_INI, "Discord", "WebhookUrl", "")
        legacyUsr := IniRead(CONFIG_INI, "Discord", "Username", "")
        if (legacyUrl != "") {
            savedWebhooks.Push({label: "Default Webhook", url: legacyUrl, username: legacyUsr})
            selectedWebhookIdx := 1
            SaveWebhooksToIni()
        }
    }

    if (savedWebhooks.Length = 0)
        selectedWebhookIdx := 1
    else if (selectedWebhookIdx < 1 || selectedWebhookIdx > savedWebhooks.Length)
        selectedWebhookIdx := 1
}

SaveWebhooksToIni() {
    global savedWebhooks, selectedWebhookIdx, CONFIG_INI, MAX_SAVED_WEBHOOKS
    IniWrite(savedWebhooks.Length, CONFIG_INI, "Webhooks", "Count")
    IniWrite(selectedWebhookIdx, CONFIG_INI, "Webhooks", "Selected")
    Loop MAX_SAVED_WEBHOOKS {
        i := A_Index
        if (i <= savedWebhooks.Length) {
            IniWrite(savedWebhooks[i].label, CONFIG_INI, "Webhooks", "Label" i)
            IniWrite(savedWebhooks[i].url, CONFIG_INI, "Webhooks", "Url" i)
            IniWrite(savedWebhooks[i].username, CONFIG_INI, "Webhooks", "User" i)
        } else {
            try IniDelete(CONFIG_INI, "Webhooks", "Label" i)
            try IniDelete(CONFIG_INI, "Webhooks", "Url" i)
            try IniDelete(CONFIG_INI, "Webhooks", "User" i)
        }
    }
}

OnChatKeyDown(wParam, lParam, msg, hwnd) {
    global activeChatMsgHwnd, activeChatSendFn
    if (wParam = 0x0D && activeChatMsgHwnd && hwnd = activeChatMsgHwnd) {
        ; Plain Enter sends message; Shift+Enter inserts a normal newline
        if (!GetKeyState("Shift", "P") && !GetKeyState("Ctrl", "P")) {
            if HasMethod(activeChatSendFn)
                SetTimer(activeChatSendFn, -1)
            return 0
        }
    }
}

BuildChatTabPopover() {
    global savedWebhooks, selectedWebhookIdx, chatHistory, isBuildingPopover, currentMain
    global popGui, activeChatMsgHwnd, activeChatSendFn
    global CLR_CARD_NAVY, CLR_BG_INPUT, CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, CLR_TEXT_MUTED
    global CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT

    prevBuild := isBuildingPopover
    isBuildingPopover := true
    try {
        CloseGfxPopup()
        OnMessage(0x0100, OnChatKeyDown, 0)
        activeChatMsgHwnd := 0
        activeChatSendFn := ""
        oldPop := popGui

        GetSidebarPopoverGeometry(&popX, &popW, &anchorBottomY)
        totalH := 330
        popY := anchorBottomY - totalH

        newPop := Gui("-Caption", "RobloxWebhookChatPopover")
        newPop.BackColor := CLR_CARD_NAVY
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN, "Segoe UI")
        newPop.OnEvent("Close", (*) => CloseSidebarPopover())

        ; Outer #315EFD border
        newPop.AddText("x0 y0 w" popW " h1 Background" CLR_ACCENT)
        newPop.AddText("x0 y" (totalH - 1) " w" popW " h1 Background" CLR_ACCENT)
        newPop.AddText("x0 y0 w1 h" totalH " Background" CLR_ACCENT)
        newPop.AddText("x" (popW - 1) " y0 w1 h" totalH " Background" CLR_ACCENT)

        newPop.SetFont("s8 Bold c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y7 w" (popW - 48) " h18 +0x200", "DISCORD WEBHOOK CHAT")
        btnCloseChat := CreateTintedButton(newPop, popW - 34, 5, 22, 20, "✕", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, (*) => CloseActivePopoverAndFocusMain())
        btnCloseChat.lbl.SetFont("s8 Bold")
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)

        ; Saved Webhook Selector Dropdown + Edit List ('✎') Button
        ddItems := []
        for idx, wh in savedWebhooks {
            tag := (wh.username != "") ? (" (" wh.username ")") : ""
            ddItems.Push(wh.label . tag)
        }
        if (ddItems.Length = 0)
            ddItems.Push("No webhooks saved (click ✎)")

        ddWebhook := newPop.AddDropDownList("x12 y28 w" (popW - 64) " Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN, ddItems)
        if (savedWebhooks.Length > 0) {
            if (selectedWebhookIdx < 1 || selectedWebhookIdx > savedWebhooks.Length)
                selectedWebhookIdx := 1
            ddWebhook.Choose(selectedWebhookIdx)
        } else {
            ddWebhook.Choose(1)
        }

        ddWebhook.OnEvent("Change", (ctrl, *) => (
            savedWebhooks.Length > 0 ? (
                selectedWebhookIdx := ctrl.Value,
                SaveWebhooksToIni(),
                statusLbl.Value := "Target: " savedWebhooks[selectedWebhookIdx].label
            ) : 0
        ))

        btnManage := CreateTintedButton(newPop, popW - 48, 28, 36, 23, "✎", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => BuildWebhookManagerPopover())
        btnManage.lbl.SetFont("s10 Bold")

        ; Sent Message History Log
        newPop.SetFont("s8 Norm c" CLR_TEXT_MAIN)
        logEdt := newPop.AddEdit("x12 y57 w" (popW - 24) " h128 ReadOnly Multi -WantReturn Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN)
        RefreshChatLog(logEdt)

        initStatus := (savedWebhooks.Length > 0)
            ? ("Target: " savedWebhooks[selectedWebhookIdx].label)
            : "Click ✎ above to add a Discord Webhook."
        statusLbl := newPop.AddText("x12 y189 w" (popW - 24) " h16 c" CLR_TEXT_MUTED, initStatus)

        ; Taller Multi-Line Message Textbox (Enter = Send, Shift+Enter = Newline)
        newPop.SetFont("s9 Norm c" CLR_TEXT_MAIN)
        msgEdt := newPop.AddEdit("x12 y209 w" (popW - 24) " h76 Multi Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN)

        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y294 w" (popW - 96) " h24 +0x200", "Enter: Send  |  Shift+Enter: New line")

        sendCallback := (*) => SendSelectedWebhookMessage(msgEdt, logEdt, statusLbl)
        btnSend := CreateTintedButton(newPop, popW - 84, 291, 72, 28, "Send", CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, sendCallback)
        btnSend.lbl.SetFont("s9 Bold")

        activeChatMsgHwnd := msgEdt.Hwnd
        activeChatSendFn := sendCallback
        OnMessage(0x0100, OnChatKeyDown)

        popGui := newPop
        popGui.Show("x" popX " y" popY " w" popW " h" totalH)
        if (currentMain && WinExist(currentMain))
            RaiseManagedGroup(currentMain)
        msgEdt.Focus()
        if IsObject(oldPop) {
            try oldPop.Destroy()
        }
    } finally {
        isBuildingPopover := prevBuild
    }
}

BuildWebhookManagerPopover() {
    global savedWebhooks, selectedWebhookIdx, editingWebhookIdx, MAX_SAVED_WEBHOOKS, isBuildingPopover, currentMain
    global popGui, popState, activeChatMsgHwnd, activeChatSendFn
    global CLR_CARD_NAVY, CLR_BG_INPUT, CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, CLR_TEXT_MUTED
    global CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT

    prevBuild := isBuildingPopover
    isBuildingPopover := true
    try {
        CloseGfxPopup()
        OnMessage(0x0100, OnChatKeyDown, 0)
        activeChatMsgHwnd := 0
        activeChatSendFn := ""
        oldPop := popGui

        editingWebhookIdx := 0
        GetSidebarPopoverGeometry(&popX, &popW, &anchorBottomY)
        totalH := 346
        popY := anchorBottomY - totalH

        newPop := Gui("-Caption", "RobloxWebhookManagerPopover")
        newPop.BackColor := CLR_CARD_NAVY
        newPop.SetFont("s8 Norm c" CLR_TEXT_MAIN, "Segoe UI")
        newPop.OnEvent("Close", (*) => CloseSidebarPopover())

        ; Outer #315EFD border
        newPop.AddText("x0 y0 w" popW " h1 Background" CLR_ACCENT)
        newPop.AddText("x0 y" (totalH - 1) " w" popW " h1 Background" CLR_ACCENT)
        newPop.AddText("x0 y0 w1 h" totalH " Background" CLR_ACCENT)
        newPop.AddText("x" (popW - 1) " y0 w1 h" totalH " Background" CLR_ACCENT)

        ; Header + Back to Chat button + Close button
        newPop.SetFont("s8 Bold c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y10 w" (popW - 114) " h18 +0x200", "SAVED WEBHOOKS (" MAX_SAVED_WEBHOOKS " MAX)")
        btnBack := CreateTintedButton(newPop, popW - 96, 7, 58, 22, "← Chat", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => BuildChatTabPopover())
        btnBack.lbl.SetFont("s8 Bold")
        btnCloseMgr := CreateTintedButton(newPop, popW - 34, 7, 22, 22, "✕", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, (*) => CloseActivePopoverAndFocusMain())
        btnCloseMgr.lbl.SetFont("s8 Bold")

        ; Saved Webhook Rows (Select | Label + Masked URL | Edit | Delete)
        whRows := []
        yRow := 34
        Loop MAX_SAVED_WEBHOOKS {
            idx := A_Index
            btnSel := CreateTintedButton(newPop, 12, yRow, 24, 22, "•", CLR_BG_INPUT, CLR_ACCENT, CLR_TEXT_MAIN, ((i, *) => SelectWebhookFromList(i)).Bind(idx))
            lblInfo := newPop.AddText("x40 y" yRow " w" (popW - 110) " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN " +0x200", "")
            btnEdt := CreateTintedButton(newPop, popW - 66, yRow, 26, 22, "✎", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, ((i, *) => LoadWebhookIntoEditor(i)).Bind(idx))
            btnDel := CreateTintedButton(newPop, popW - 38, yRow, 26, 22, "✕", CLR_RED_BG, CLR_RED_BDR, CLR_RED_TXT, ((i, *) => DeleteSavedWebhook(i)).Bind(idx))

            whRows.Push({sel: btnSel, info: lblInfo, edt: btnEdt, del: btnDel})
            yRow += 26
        }

        emptyWhLbl := newPop.AddText("x12 y38 w" (popW - 24) " h22 c" CLR_TEXT_MUTED " Center +0x200", "No webhooks saved yet. Add one below.")

        ; Divider before Add / Edit Form
        newPop.AddText("x12 y168 w" (popW - 24) " h1 Background" CLR_ACCENT)

        formTitle := newPop.AddText("x12 y174 w" (popW - 24) " h16 c" CLR_ACCENT, "ADD NEW WEBHOOK")
        formTitle.SetFont("s8 Bold")

        newPop.SetFont("s8 Norm c" CLR_TEXT_MUTED)
        newPop.AddText("x12 y195 w48 h22 +0x200", "Label:")
        newPop.AddText("x12 y222 w48 h22 +0x200", "Sender:")
        newPop.AddText("x12 y249 w48 h22 +0x200", "URL:")

        newPop.SetFont("s8 Norm c" CLR_TEXT_MAIN)
        edtLabel := newPop.AddEdit("x62 y195 w" (popW - 74) " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN)
        edtUser  := newPop.AddEdit("x62 y222 w" (popW - 74) " h22 Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN)
        edtUrl   := newPop.AddEdit("x62 y249 w" (popW - 124) " h22 Password Background" CLR_BG_INPUT " c" CLR_TEXT_MAIN)

        isMasked := true
        btnEye := CreateTintedButton(newPop, popW - 58, 249, 46, 22, "Show", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => (
            isMasked := !isMasked,
            edtUrl.Opt(isMasked ? "+Password" : "-Password"),
            btnEye.SetText(isMasked ? "Show" : "Hide")
        ))

        btnW := (popW - 30) // 2
        btnSaveWh := CreateTintedButton(newPop, 12, 280, btnW, 28, "Add Webhook", CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT, (*) => SaveOrUpdateWebhookFromForm())
        btnClearWh := CreateTintedButton(newPop, 18 + btnW, 280, btnW, 28, "Clear / New", CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, (*) => ClearWebhookEditorForm())
        btnSaveWh.lbl.SetFont("s8 Bold")

        mgrStatus := newPop.AddText("x12 y314 w" (popW - 24) " h20 c" CLR_TEXT_MUTED " +0x200", "Click ✓/• to select, ✎ to edit, or ✕ to remove.")

        popState := {
            whRows: whRows, emptyLbl: emptyWhLbl, formTitle: formTitle,
            edtLabel: edtLabel, edtUser: edtUser, edtUrl: edtUrl,
            btnSaveWh: btnSaveWh, mgrStatus: mgrStatus
        }

        popGui := newPop
        RefreshWebhookManagerRows()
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

MaskWebhookPreview(url) {
    if (StrLen(url) <= 10)
        return "••••••••"
    return "•••/" SubStr(url, -6)
}

RefreshWebhookManagerRows() {
    global savedWebhooks, selectedWebhookIdx, popGui, popState
    global CLR_BG_INPUT, CLR_TINT_DARK, CLR_ACCENT, CLR_TEXT_MAIN, CLR_GREEN_BG, CLR_GREEN_BDR, CLR_GREEN_TXT

    if (!GetGuiHwnd(popGui) || !popState.HasOwnProp("whRows"))
        return

    for idx, row in popState.whRows {
        if (idx <= savedWebhooks.Length) {
            wh := savedWebhooks[idx]
            isSelected := (idx = selectedWebhookIdx)
            row.sel.SetText(isSelected ? "✓" : "•")
            row.sel.SetColors(isSelected ? CLR_GREEN_BG : CLR_BG_INPUT, isSelected ? CLR_GREEN_BDR : CLR_ACCENT, isSelected ? CLR_GREEN_TXT : CLR_TEXT_MAIN)

            usrTag := (wh.username != "") ? (" [" wh.username "]") : ""
            row.info.Value := " " wh.label . usrTag "  (" MaskWebhookPreview(wh.url) ")"

            row.sel.SetVisible(true)
            row.info.Visible := true
            row.edt.SetVisible(true)
            row.del.SetVisible(true)
        } else {
            row.sel.SetVisible(false)
            row.info.Visible := false
            row.edt.SetVisible(false)
            row.del.SetVisible(false)
        }
    }

    popState.emptyLbl.Visible := (savedWebhooks.Length = 0)
}

SelectWebhookFromList(idx) {
    global savedWebhooks, selectedWebhookIdx, popState
    if (idx < 1 || idx > savedWebhooks.Length)
        return
    selectedWebhookIdx := idx
    SaveWebhooksToIni()
    RefreshWebhookManagerRows()
    popState.mgrStatus.Value := "Selected: " savedWebhooks[idx].label
}

LoadWebhookIntoEditor(idx) {
    global savedWebhooks, editingWebhookIdx, popState
    if (idx < 1 || idx > savedWebhooks.Length)
        return
    editingWebhookIdx := idx
    wh := savedWebhooks[idx]
    popState.formTitle.Value := "EDITING: " wh.label
    popState.edtLabel.Value := wh.label
    popState.edtUser.Value := wh.username
    popState.edtUrl.Value := wh.url
    popState.btnSaveWh.SetText("Update Webhook")
    popState.mgrStatus.Value := "Editing '" wh.label "' — click Update Webhook to save."
}

ClearWebhookEditorForm() {
    global editingWebhookIdx, popState
    editingWebhookIdx := 0
    popState.formTitle.Value := "ADD NEW WEBHOOK"
    popState.edtLabel.Value := ""
    popState.edtUser.Value := ""
    popState.edtUrl.Value := ""
    popState.btnSaveWh.SetText("Add Webhook")
    popState.mgrStatus.Value := "Form cleared. Enter details to add a new webhook."
}

SaveOrUpdateWebhookFromForm() {
    global savedWebhooks, selectedWebhookIdx, editingWebhookIdx, MAX_SAVED_WEBHOOKS, popState

    lbl := Trim(popState.edtLabel.Value)
    usr := Trim(popState.edtUser.Value)
    url := Trim(popState.edtUrl.Value)

    if (url = "") {
        popState.mgrStatus.Value := "Webhook URL is required."
        return
    }
    if (lbl = "")
        lbl := "Webhook " (editingWebhookIdx > 0 ? editingWebhookIdx : (savedWebhooks.Length + 1))

    if (editingWebhookIdx > 0 && editingWebhookIdx <= savedWebhooks.Length) {
        savedWebhooks[editingWebhookIdx] := {label: lbl, url: url, username: usr}
        selectedWebhookIdx := editingWebhookIdx
        SaveWebhooksToIni()
        RefreshWebhookManagerRows()
        popState.mgrStatus.Value := "Updated '" lbl "'."
        ClearWebhookEditorForm()
    } else {
        if (savedWebhooks.Length >= MAX_SAVED_WEBHOOKS) {
            popState.mgrStatus.Value := "Max " MAX_SAVED_WEBHOOKS " webhooks reached. Delete one first."
            return
        }
        savedWebhooks.Push({label: lbl, url: url, username: usr})
        selectedWebhookIdx := savedWebhooks.Length
        SaveWebhooksToIni()
        RefreshWebhookManagerRows()
        ClearWebhookEditorForm()
        popState.mgrStatus.Value := "Added & selected '" lbl "'."
    }
}

DeleteSavedWebhook(idx) {
    global savedWebhooks, selectedWebhookIdx, editingWebhookIdx, popState
    if (idx < 1 || idx > savedWebhooks.Length)
        return

    removedName := savedWebhooks[idx].label
    savedWebhooks.RemoveAt(idx)

    if (editingWebhookIdx = idx)
        ClearWebhookEditorForm()
    else if (editingWebhookIdx > idx)
        editingWebhookIdx -= 1

    if (savedWebhooks.Length = 0)
        selectedWebhookIdx := 1
    else if (selectedWebhookIdx > savedWebhooks.Length)
        selectedWebhookIdx := savedWebhooks.Length

    SaveWebhooksToIni()
    RefreshWebhookManagerRows()
    popState.mgrStatus.Value := "Deleted '" removedName "'."
}

RefreshChatLog(logEdt) {
    global chatHistory
    if (chatHistory.Length = 0) {
        logEdt.Value := "No messages sent this session yet."
        return
    }
    out := ""
    for entry in chatHistory {
        out .= "[" entry.time " → " entry.target "] " entry.text " (" entry.status ")`r`n"
    }
    logEdt.Value := RTrim(out, "`r`n")
    SendMessage(0x0115, 7, 0, logEdt.Hwnd) ; WM_VSCROLL, SB_BOTTOM
}

EscapeJsonString(str) {
    str := StrReplace(str, "\", "\\")
    str := StrReplace(str, '"', '\"')
    str := StrReplace(str, "`r", "\r")
    str := StrReplace(str, "`n", "\n")
    str := StrReplace(str, "`t", "\t")
    return str
}

SendSelectedWebhookMessage(msgEdt, logEdt, statusLbl) {
    global savedWebhooks, selectedWebhookIdx, chatHistory

    if (savedWebhooks.Length = 0 || selectedWebhookIdx < 1 || selectedWebhookIdx > savedWebhooks.Length) {
        statusLbl.Value := "No webhook selected — click ✎ to add one first."
        return
    }

    content := Trim(msgEdt.Value, " `t`r`n")
    if (content = "")
        return

    wh := savedWebhooks[selectedWebhookIdx]
    msgEdt.Value := ""
    statusLbl.Value := "Sending to " wh.label "..."

    payload := '{"content":"' EscapeJsonString(content) '"'
    if (wh.username != "")
        payload .= ',"username":"' EscapeJsonString(wh.username) '"'
    payload .= '}'

    statusText := "Sent"
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.Open("POST", wh.url, true) ; Async = true so Roblox & auto-clicker never stall
        http.SetRequestHeader("Content-Type", "application/json")
        http.Send(payload)
        if !http.WaitForResponse(4) {
            statusText := "Timed out"
        } else {
            code := http.Status
            if (code >= 200 && code < 300) {
                statusText := "✓ Sent"
                statusLbl.Value := "Delivered to " wh.label " (" FormatTime(, "HH:mm:ss") ")."
            } else {
                statusText := "Error " code
                statusLbl.Value := "Discord returned HTTP " code "."
            }
        }
    } catch {
        statusText := "Failed"
        statusLbl.Value := "Request failed: check Webhook URL in ✎."
    }

    chatHistory.Push({time: FormatTime(, "HH:mm"), target: wh.label, text: content, status: statusText})
    if (chatHistory.Length > 30)
        chatHistory.RemoveAt(1)
    RefreshChatLog(logEdt)
    msgEdt.Focus()
}