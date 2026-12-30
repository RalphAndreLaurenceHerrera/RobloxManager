#Requires AutoHotkey v2.0
#SingleInstance Force
SendMode("Input")
SetMouseDelay(-1)
CoordMode("Mouse", "Screen")

; ==============================================================================
; CONFIGURATION & THEME COLORS
; ==============================================================================
global USE_CURSOR_LOCK := false ; Set to true to re-enable F7 cursor lock
global MAX_ACTIVE_ROBLOX := 5
global MAX_INACTIVE_SLOTS := 10
global MAX_SAVED_WEBHOOKS := 5
global CONFIG_INI := A_ScriptDir "\webhook_config.ini"
global CUSTOM_MACRO_DIR := A_ScriptDir "\custom-macro"

global CLR_BG_DARK    := "090A0F"
global CLR_BG_PANEL   := "0D101B"
global CLR_CARD_NAVY  := "08164F"
global CLR_BG_INPUT   := "0E1429"
global CLR_TINT_DARK  := "132463"
global CLR_ACCENT     := "315EFD"
global CLR_TEXT_MAIN  := "F0F4FF"
global CLR_TEXT_MUTED := "7B93DB"
global CLR_GREEN_BG   := "0D2B22"
global CLR_GREEN_BDR  := "22C55E"
global CLR_GREEN_TXT  := "86EFAC"
global CLR_RED_BG     := "2B1117"
global CLR_RED_BDR    := "EF4444"
global CLR_RED_TXT    := "FCA5A5"

; ==============================================================================
; SHARED STATE VARIABLES
; ==============================================================================
global dockGui := ""
global botDockGui := ""
global exitGui := ""
global divVGui := ""
global divHGui := ""
global divSplitGui := ""
global chromeBounds := {x: -1, y: -1, w: -1, h: -1}
global chromeVisible := true
global dockTabs := {}          ; {edit, auto, macros, chat} button objects
global labelPool := []         ; Reusable pool of {gui, name}
global timerPool := []         ; Reusable pool of {gui, txt, hwnd, lastText, lastColor}
global activeWindows := []     ; Array of {hwnd, name, type, farmAltTab, useF1, autoCycle, gfxLevel, lastSwitchTick}
global inactiveWindows := []   ; Array of {hwnd, name, type, farmAltTab, useF1, autoCycle, gfxLevel, lastSwitchTick}
global currentMain := 0
global labelsVisible := true
global cursorLocked := false
global isSwapping := false
global isBuildingPopover := false
global wasGroupFocused := false
global lastRaisedFg := 0

; Split Screen State (max 2 active Roblox windows: Horizontal or Vertical)
global splitMode := false
global splitOrientation := "Horizontal" ; "Horizontal" (top/bottom) or "Vertical" (left/right)
global splitScreen1Hwnd := 0
global splitScreen2Hwnd := 0

; Custom Macros State (folder-categorized scripts in custom-macro\<folder>\*.ahk)
global customMacros := []      ; Array of {key, folder, name, path, enabled}
global runningMacros := Map()  ; key -> PID

; Sidebar Popover, Graphics Popup, F8 Init Window & Arrange Mode State
global activeTab := ""         ; "", "edit", "split", "chat", "auto"
global popGui := ""
global popState := {}
global gfxPopGui := ""
global initGui := ""
global initState := {}
global arrangeGui := ""
global arrangeState := {}

; Discord Webhook Chat & Saved List State
global savedWebhooks := []     ; Array of {label, url, username}
global selectedWebhookIdx := 1
global editingWebhookIdx := 0  ; 0 = adding new, >0 = editing existing index
global chatHistory := []       ; Array of {time, target, text, status}
global activeChatMsgHwnd := 0
global activeChatSendFn := ""

; Auto Screenshot, Auto Disconnect & Top-Right Timer Settings
global autoScreenshotEnabled := false
global autoScreenshotIntervalMin := 15.0
global screenshotWebhookIdx := 1
global lastScreenshotTick := 0
global screenshotSending := false
global autoDisconnectEnabled := false
global disconnectCooldownMin := 2.0
global lastDisconnectAlertTick := 0
global disconnectChecking := false
global showWindowTimers := true
global timerWhiteMaxMin := 5.0
global timerBlueMaxMin := 10.0
global resetXmlGfxOnInit := true

; ==============================================================================
; STARTUP INITIALIZATION (MUST STAY ABOVE #Include MODULES)
; ==============================================================================
LoadSavedWebhooks()
LoadTimerAndAutoSettings()
LoadLayoutSettings()
ScanCustomMacros()
OnMessage(0x0021, OnNoActivateMouseDown) ; Prevent dock/exit buttons from stealing focus
OnMessage(0x5001, OnMacroIpcMessage)     ; IPC for custom-macro\_rm_api.ahk
OnExit((*) => StopAllCustomMacros())
A_TrayMenu.Add()
A_TrayMenu.Add("Open Init / Settings", (*) => OpenInitSettingsWindow())
SetTimer(MonitorFocus, 150)
SetTimer(AutoScreenshotTick, 1000)
SetTimer(DisconnectMonitorTick, 3000)
SetTimer(OpenInitSettingsWindow, -150)

; ==============================================================================
; LOAD MODULES
; ==============================================================================
#Include "modules\ConfigAndHelpers.ahk"
#Include "modules\WindowLayoutAndZOrder.ahk"
#Include "modules\RotationAndGraphics.ahk"
#Include "modules\Popovers_EditAndSplit.ahk"
#Include "modules\Popover_WebhookChat.ahk"
#Include "modules\Popover_AutoAndTimers.ahk"
#Include "modules\HotkeysAndClicker.ahk"